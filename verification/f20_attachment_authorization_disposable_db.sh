#!/usr/bin/env bash
# F20 attachment authorization: end-to-end check in DISPOSABLE databases.
#
#   bash verification/f20_attachment_authorization_disposable_db.sh <supabase-postgres-image>
#
# <supabase-postgres-image> is the image the local Supabase stack runs, for
# example the image ID shown by:
#   docker inspect <local-db-container> --format '{{.Image}}'
#
# The script never connects to an existing database. It starts two new
# containers from the image (no volume or port mappings, removed on exit):
#
#   baseline    every migration except the F20 attachment migration
#   remediated  every migration
#
# In each it adds a minimal storage-api stand-in (storage.buckets,
# storage.objects, storage.foldername) with API-role grants, applies the
# migrations, records a catalog snapshot, runs
# verification/f20_attachment_authorization.sql and the existing F19 SQL
# suites, and then compares the two runs:
#   * the F20 suite must FAIL in the baseline (the defect is present) and
#     PASS in the remediated database;
#   * financial_requests and workflow_events policies, triggers and grants
#     must be identical in both;
#   * applying the F20 migration a second time must succeed and leave the
#     catalog unchanged;
#   * each F19 suite must end the same way in both (differential check; on
#     this base the F19 suites stop early for reasons unrelated to F20).
# Storage checks run against the stand-in, so they establish policy logic
# only, not Storage API behaviour.

set -euo pipefail

IMAGE="${1:?usage: $0 <supabase-postgres-image>}"
F20_MIGRATION="20261202120000_f20_attachment_authorization.sql"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MIGRATIONS="$ROOT/supabase/migrations"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/f20-attachment-verify.XXXXXX")"
NAMES=()

cleanup() {
  for name in "${NAMES[@]}"; do docker stop "$name" >/dev/null 2>&1 || true; done
}
trap cleanup EXIT

start_container() {
  local name="$1"
  NAMES+=("$name")
  docker run -d --rm --name "$name" -e POSTGRES_PASSWORD="$(openssl rand -hex 16)" "$IMAGE" \
    -c listen_addresses='*' >/dev/null
  for _ in $(seq 1 90); do
    docker exec "$name" pg_isready -U postgres -h localhost >/dev/null 2>&1 && break
    sleep 2
  done
  sleep 2
  docker exec "$name" pg_isready -U postgres -h localhost >/dev/null
  docker exec -i "$name" psql -U supabase_admin -d postgres -X -q -v ON_ERROR_STOP=1 <<'SQL'
GRANT USAGE ON SCHEMA storage TO postgres, anon, authenticated, service_role;
CREATE TABLE IF NOT EXISTS storage.buckets (id TEXT PRIMARY KEY, name TEXT NOT NULL, public BOOLEAN DEFAULT false);
CREATE TABLE IF NOT EXISTS storage.objects (id UUID PRIMARY KEY DEFAULT gen_random_uuid(), bucket_id TEXT, name TEXT, owner UUID);
ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION storage.foldername(name TEXT) RETURNS TEXT[] LANGUAGE sql IMMUTABLE AS
  $$ SELECT (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
ALTER TABLE storage.buckets OWNER TO postgres;
ALTER TABLE storage.objects OWNER TO postgres;
-- Stand-in assumption: API roles hold table privileges on storage.objects, as
-- on a Supabase project, so that RLS policies decide access. Not verified
-- against a real Storage service.
GRANT SELECT, INSERT, UPDATE, DELETE ON storage.objects TO anon, authenticated, service_role;
SQL
  docker exec "$name" mkdir -p /tmp/f20
  docker cp "$ROOT/verification/f20_attachment_authorization.sql" "$name:/tmp/f20/f20_attachment_authorization.sql"
  docker cp "$ROOT/verification/f20_attachment_existing_record_assessment.sql" "$name:/tmp/f20/f20_attachment_existing_record_assessment.sql"
}

apply_migrations() {
  local name="$1" include_f20="$2"
  for f in $(ls "$MIGRATIONS"/*.sql | sort); do
    if [[ "$(basename "$f")" == "$F20_MIGRATION" && "$include_f20" != "yes" ]]; then continue; fi
    docker exec -i -e PGOPTIONS="-c client_min_messages=warning" "$name" \
      psql -U postgres -d postgres -X -q -v ON_ERROR_STOP=1 --single-transaction < "$f" >/dev/null
    echo "   applied $(basename "$f")"
  done
}

snapshot() {
  local name="$1" file="$2"
  docker exec -i "$name" psql -U postgres -d postgres -X -At -v ON_ERROR_STOP=1 <<'SQL' > "$file"
SELECT 'policy|' || c.relname || '|' || p.polname || '|' || p.polcmd::TEXT || '|' || p.polroles::regrole[]::TEXT
       || '|' || COALESCE(pg_get_expr(p.polqual, p.polrelid), '') || '|' || COALESCE(pg_get_expr(p.polwithcheck, p.polrelid), '')
FROM pg_policy p JOIN pg_class c ON c.oid = p.polrelid
WHERE p.polrelid IN ('public.financial_requests'::regclass, 'public.workflow_events'::regclass,
                     'public.request_attachments'::regclass, 'storage.objects'::regclass)
UNION ALL
SELECT 'trigger|' || c.relname || '|' || t.tgname || '|' || t.tgenabled::TEXT || '|' || t.tgfoid::regproc::TEXT
FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid
WHERE NOT t.tgisinternal
  AND t.tgrelid IN ('public.financial_requests'::regclass, 'public.workflow_events'::regclass, 'public.request_attachments'::regclass)
UNION ALL
SELECT 'acl|' || c.relname || '|' || COALESCE(c.relacl::TEXT, '')
FROM pg_class c
WHERE c.oid IN ('public.financial_requests'::regclass, 'public.workflow_events'::regclass,
                'public.request_attachments'::regclass, 'storage.objects'::regclass)
ORDER BY 1;
SQL
  for table in financial_requests workflow_events request_attachments; do
    if ! grep -q "|$table|" "$file"; then
      echo "FAIL: catalog snapshot $file has no entries for $table." >&2
      exit 1
    fi
  done
}

run_f20_suite() {
  local name="$1" file="$2"
  set +e
  docker exec "$name" psql -U postgres -d postgres -X -v disposable=1 -f /tmp/f20/f20_attachment_authorization.sql > "$file" 2>&1
  local status=$?
  set -e
  return $status
}

run_f19_suites() {
  local name="$1" dir="$2"
  mkdir -p "$dir"
  for suite in f19_5_4_1_security_hardening.sql f19_5_4_2_event_provenance.sql f19_2_status_guard.sql f19_2_regression.sql; do
    set +e
    docker exec -i "$name" psql -U postgres -d postgres -X -v disposable=1 -v ON_ERROR_STOP=1 \
      < "$ROOT/verification/$suite" > "$dir/$suite.log" 2>&1
    echo "exit=$?" >> "$dir/$suite.log"
    set -e
    # Normalized outcome: PASS/FAIL/ERROR/NOTICE lines and the exit status, with UUIDs masked.
    grep -E 'PASS|passed|FAIL|ERROR|exit=' "$dir/$suite.log" \
      | sed -E 's/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/<uuid>/g' > "$dir/$suite.outcome" || true
  done
}

echo "== output directory: $OUT"

echo "== baseline: new container, every migration except $F20_MIGRATION"
BASE="f20-attach-base-$(openssl rand -hex 4)"
start_container "$BASE"
apply_migrations "$BASE" no
snapshot "$BASE" "$OUT/catalog_baseline.txt"
if run_f20_suite "$BASE" "$OUT/f20_suite_baseline.txt"; then
  echo "FAIL: the F20 suite passed without the F20 migration; it does not detect the defect." >&2
  exit 1
fi
echo "   F20 suite fails as expected without the migration: $(grep -m1 -E 'FAIL' "$OUT/f20_suite_baseline.txt" || echo '(no FAIL line)')"
run_f19_suites "$BASE" "$OUT/f19_baseline"
docker stop "$BASE" >/dev/null

echo "== remediated: new container, every migration"
FIXED="f20-attach-fixed-$(openssl rand -hex 4)"
start_container "$FIXED"
apply_migrations "$FIXED" yes
snapshot "$FIXED" "$OUT/catalog_remediated.txt"

echo "== reapplication: $F20_MIGRATION applied a second time"
docker exec -i -e PGOPTIONS="-c client_min_messages=warning" "$FIXED" \
  psql -U postgres -d postgres -X -q -v ON_ERROR_STOP=1 --single-transaction < "$MIGRATIONS/$F20_MIGRATION" >/dev/null
snapshot "$FIXED" "$OUT/catalog_reapplied.txt"
if diff "$OUT/catalog_remediated.txt" "$OUT/catalog_reapplied.txt" >/dev/null; then
  echo "   reapplied without error; policies, triggers and grants identical to the first application"
else
  echo "FAIL: reapplying the migration changed the catalog:" >&2
  diff "$OUT/catalog_remediated.txt" "$OUT/catalog_reapplied.txt" >&2 || true
  exit 1
fi

if ! run_f20_suite "$FIXED" "$OUT/f20_suite_remediated.txt"; then
  echo "FAIL: the F20 suite failed with the F20 migration:" >&2
  grep -E 'FAIL|ERROR' "$OUT/f20_suite_remediated.txt" >&2 || tail -20 "$OUT/f20_suite_remediated.txt" >&2
  exit 1
fi
grep -E 'NOTICE:  (PASS|CHARACTERIZED)|verification passed' "$OUT/f20_suite_remediated.txt" | sed -E 's/^.*NOTICE:  /   /; s/^F20/   F20/'
run_f19_suites "$FIXED" "$OUT/f19_remediated"
docker stop "$FIXED" >/dev/null

echo "== unchanged objects: financial_requests and workflow_events policies, triggers and grants"
if diff <(grep -E '\|(financial_requests|workflow_events)\|' "$OUT/catalog_baseline.txt") \
        <(grep -E '\|(financial_requests|workflow_events)\|' "$OUT/catalog_remediated.txt"); then
  echo "   identical"
else
  echo "FAIL: financial_requests or workflow_events changed." >&2
  exit 1
fi

echo "== F19 suites: same outcome with and without the F20 migration"
for suite in f19_5_4_1_security_hardening.sql f19_5_4_2_event_provenance.sql f19_2_status_guard.sql f19_2_regression.sql; do
  if diff -q "$OUT/f19_baseline/$suite.outcome" "$OUT/f19_remediated/$suite.outcome" >/dev/null; then
    echo "   $suite: same outcome ($(tail -1 "$OUT/f19_remediated/$suite.outcome"))"
  else
    echo "FAIL: $suite outcome differs:" >&2
    diff "$OUT/f19_baseline/$suite.outcome" "$OUT/f19_remediated/$suite.outcome" >&2 || true
    exit 1
  fi
done

echo "== request_attachments and Storage: before (baseline) and after (remediated)"
diff <(grep -E '\|(request_attachments|objects)\|' "$OUT/catalog_baseline.txt") \
     <(grep -E '\|(request_attachments|objects)\|' "$OUT/catalog_remediated.txt") | sed 's/^/   /' || true

echo "F20 attachment authorization disposable-database verification passed. Logs: $OUT"
