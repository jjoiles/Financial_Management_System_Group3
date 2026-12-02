-- F20 attachment authorization regression checks
-- (supabase/migrations/20261202120000_f20_attachment_authorization.sql).
--
-- DISPOSABLE DATABASE ONLY. Run through the runner, which starts a new
-- container, applies every migration and runs this script with
-- -v disposable=1:
--   bash verification/f20_attachment_authorization_disposable_db.sh <supabase-postgres-image>
--
-- Requirements: docs/F20_Attachment_Authorization_Decision_Record.md (AA-1 to
-- AA-8) and docs/F20_Attachment_Authorization_Implementation_Plan.md (tests
-- T1 to T29; G1 to G4, G7, G8-c).
--
-- The connection must be the table owner (postgres) and a member of anon,
-- authenticated and service_role. Fixture users and requests are committed
-- once; every test section then runs in its own transaction and ends with
-- ROLLBACK. Storage checks run against the runner's storage.objects
-- stand-in, so they establish policy logic only, not Storage API behaviour.
-- T24 to T27 and T29 characterize accepted residual risks or unresolved items;
-- they report behaviour and do not assert that it is blocked.

\set ON_ERROR_STOP on
SET timezone = 'UTC';

\if :{?disposable}
\else
  \echo 'Refusing to run: this script is for the disposable database only (use verification/f20_attachment_authorization_disposable_db.sh).'
  \quit
\endif

-- ------------------------------------------------------------
-- Session helpers (temporary; dropped when the session ends)
-- ------------------------------------------------------------

CREATE FUNCTION pg_temp.t_a() RETURNS UUID LANGUAGE sql IMMUTABLE AS $$ SELECT 'f2000000-0000-4000-8000-00000000000a'::UUID $$;
CREATE FUNCTION pg_temp.t_b() RETURNS UUID LANGUAGE sql IMMUTABLE AS $$ SELECT 'f2000000-0000-4000-8000-00000000000b'::UUID $$;
CREATE FUNCTION pg_temp.t_rev() RETURNS UUID LANGUAGE sql IMMUTABLE AS $$ SELECT 'f2000000-0000-4000-8000-0000000000e1'::UUID $$;
CREATE FUNCTION pg_temp.t_lead() RETURNS UUID LANGUAGE sql IMMUTABLE AS $$ SELECT 'f2000000-0000-4000-8000-0000000000e2'::UUID $$;
CREATE FUNCTION pg_temp.t_adm() RETURNS UUID LANGUAGE sql IMMUTABLE AS $$ SELECT 'f2000000-0000-4000-8000-0000000000e3'::UUID $$;

-- The fixture request owned by p_user.
CREATE FUNCTION pg_temp.t_req(p_user UUID) RETURNS UUID LANGUAGE sql STABLE AS $$
  SELECT id FROM public.financial_requests WHERE user_id = p_user AND title LIKE 'F20 attachment fixture%' ORDER BY title LIMIT 1
$$;

-- Runs p_sql as p_role (NULL = the owner session) with auth.uid() = p_sub; returns ROW_COUNT.
CREATE FUNCTION pg_temp.t_exec(p_role TEXT, p_sub UUID, p_sql TEXT) RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
  n INTEGER;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', COALESCE(p_sub::TEXT, ''), true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p_sub, 'role', COALESCE(p_role, 'postgres'))::TEXT, true);
  IF p_role IS NOT NULL THEN EXECUTE format('SET LOCAL ROLE %I', p_role); END IF;
  EXECUTE p_sql;
  GET DIAGNOSTICS n = ROW_COUNT;
  RESET ROLE;
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('request.jwt.claims', '', true);
  RETURN n;
END;
$$;

-- Runs a single-value query p_sql as p_role with auth.uid() = p_sub.
CREATE FUNCTION pg_temp.t_scalar(p_role TEXT, p_sub UUID, p_sql TEXT) RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE
  v BIGINT;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', COALESCE(p_sub::TEXT, ''), true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p_sub, 'role', COALESCE(p_role, 'postgres'))::TEXT, true);
  IF p_role IS NOT NULL THEN EXECUTE format('SET LOCAL ROLE %I', p_role); END IF;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('request.jwt.claims', '', true);
  RETURN v;
END;
$$;

CREATE FUNCTION pg_temp.t_assert(p_ok BOOLEAN, p_label TEXT) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_ok IS NOT TRUE THEN RAISE EXCEPTION 'FAIL: %', p_label; END IF;
END;
$$;

CREATE FUNCTION pg_temp.t_expect_rows(p_label TEXT, p_role TEXT, p_sub UUID, p_sql TEXT, p_rows INTEGER) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  n INTEGER := pg_temp.t_exec(p_role, p_sub, p_sql);
BEGIN
  IF n <> p_rows THEN RAISE EXCEPTION 'FAIL [%]: expected % row(s), got %.', p_label, p_rows, n; END IF;
END;
$$;

-- Requires p_sql to fail with p_state and, when given, a message containing p_fragment.
CREATE FUNCTION pg_temp.t_expect_error(
  p_label TEXT, p_role TEXT, p_sub UUID, p_sql TEXT, p_state TEXT, p_fragment TEXT DEFAULT NULL
) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  succeeded BOOLEAN := FALSE;
  got_state TEXT;
  got_message TEXT;
BEGIN
  BEGIN
    PERFORM pg_temp.t_exec(p_role, p_sub, p_sql);
    succeeded := TRUE;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS got_state = RETURNED_SQLSTATE, got_message = MESSAGE_TEXT;
  END;
  RESET ROLE;
  IF succeeded THEN
    RAISE EXCEPTION 'FAIL [%]: expected % but the statement succeeded.', p_label, p_state;
  END IF;
  IF got_state <> p_state OR (p_fragment IS NOT NULL AND position(p_fragment IN got_message) = 0) THEN
    RAISE EXCEPTION 'FAIL [%]: expected % "%", got % "%".', p_label, p_state, p_fragment, got_state, got_message;
  END IF;
END;
$$;

-- TRUE when p_sql succeeds as p_role; the statement's effects are kept only on success.
CREATE FUNCTION pg_temp.t_succeeds(p_role TEXT, p_sub UUID, p_sql TEXT) RETURNS BOOLEAN LANGUAGE plpgsql AS $$
DECLARE
  ok BOOLEAN := FALSE;
BEGIN
  BEGIN
    PERFORM pg_temp.t_exec(p_role, p_sub, p_sql);
    ok := TRUE;
  EXCEPTION WHEN OTHERS THEN
    ok := FALSE;
  END;
  RESET ROLE;
  RETURN ok;
END;
$$;

CREATE FUNCTION pg_temp.t_attach_sql(p_request UUID, p_user UUID, p_path TEXT, p_name TEXT DEFAULT 'synthetic.pdf', p_size INTEGER DEFAULT 1000)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT format(
    'INSERT INTO public.request_attachments (request_id, user_id, file_name, file_path, file_size, content_type) VALUES (%L, %L, %L, %L, %s, %L)',
    p_request, p_user, p_name, p_path, p_size, 'application/pdf')
$$;

CREATE FUNCTION pg_temp.t_object_sql(p_name TEXT, p_bucket TEXT DEFAULT 'request-attachments') RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT format('INSERT INTO storage.objects (bucket_id, name) VALUES (%L, %L)', p_bucket, p_name)
$$;

CREATE FUNCTION pg_temp.t_path(p_user UUID, p_request UUID, p_file TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT p_user::TEXT || '/' || p_request::TEXT || '/' || p_file
$$;

CREATE FUNCTION pg_temp.t_metadata(p_request UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT metadata FROM public.financial_requests WHERE id = p_request
$$;

CREATE FUNCTION pg_temp.t_events(p_request UUID) RETURNS INTEGER LANGUAGE sql STABLE AS $$
  SELECT count(*)::INTEGER FROM public.workflow_events WHERE request_id = p_request
$$;

CREATE FUNCTION pg_temp.t_rows(p_request UUID) RETURNS INTEGER LANGUAGE sql STABLE AS $$
  SELECT count(*)::INTEGER FROM public.request_attachments WHERE request_id = p_request
$$;

CREATE FUNCTION pg_temp.t_visible_rows_sql(p_request UUID) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT format('SELECT count(*) FROM public.request_attachments WHERE request_id = %L', p_request)
$$;

-- ------------------------------------------------------------
-- Fixture users and requests (committed once; synthetic data only)
-- ------------------------------------------------------------

BEGIN;
INSERT INTO auth.users (id) VALUES
  (pg_temp.t_a()), (pg_temp.t_b()), (pg_temp.t_rev()), (pg_temp.t_lead()), (pg_temp.t_adm())
ON CONFLICT (id) DO NOTHING;
INSERT INTO public.user_roles (user_id, role) VALUES
  (pg_temp.t_rev(), 'reviewer'::public.app_role),
  (pg_temp.t_lead(), 'leadership'::public.app_role),
  (pg_temp.t_adm(), 'admin'::public.app_role)
ON CONFLICT (user_id, role) DO NOTHING;
INSERT INTO public.financial_requests (user_id, title, requester_email, department, funding_source, amount, needed_by, priority, description)
VALUES
  (pg_temp.t_a(),    'F20 attachment fixture A',          'f20.a@howard.edu',    'Synthetic Dept A', 'department', 101.00, current_date + 30, 'medium', 'Synthetic F20 fixture'),
  (pg_temp.t_b(),    'F20 attachment fixture B',          'f20.b@howard.edu',    'Synthetic Dept B', 'department', 202.00, current_date + 30, 'medium', 'Synthetic F20 fixture'),
  (pg_temp.t_rev(),  'F20 attachment fixture reviewer',   'f20.rev@howard.edu',  'Synthetic Dept R', 'department', 303.00, current_date + 30, 'medium', 'Synthetic F20 fixture'),
  (pg_temp.t_lead(), 'F20 attachment fixture leadership', 'f20.lead@howard.edu', 'Synthetic Dept L', 'department', 404.00, current_date + 30, 'medium', 'Synthetic F20 fixture'),
  (pg_temp.t_adm(),  'F20 attachment fixture admin',      'f20.adm@howard.edu',  'Synthetic Dept D', 'department', 505.00, current_date + 30, 'medium', 'Synthetic F20 fixture');
COMMIT;

-- ------------------------------------------------------------
-- T1: requester attaches to their own request
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  ev public.workflow_events;
BEGIN
  PERFORM pg_temp.t_expect_rows('T1 own-request insert', 'authenticated', a,
    pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '1-own.pdf'), 'own.pdf', 1234), 1);
  PERFORM pg_temp.t_assert((pg_temp.t_metadata(ra) ->> 'attachmentCount')::INTEGER = 1
    AND (pg_temp.t_metadata(ra) ->> 'verifiedAttachmentBytes')::INTEGER = 1234, 'T1 F4 updates own request metadata');
  SELECT * INTO ev FROM public.workflow_events WHERE request_id = ra AND event_type = 'attachment_added';
  PERFORM pg_temp.t_assert(ev.actor_user_id = a AND ev.metadata ->> 'source' = 'db_trigger', 'T1 W2 writes attachment_added with the uploader as actor');
  RAISE NOTICE 'PASS T1 own-request insert accepted; F4 and W2 side effects as expected';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T2: cross-user insert is rejected with no side effects
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  meta_before JSONB := pg_temp.t_metadata(rb);
  events_before INTEGER := pg_temp.t_events(rb);
  rows_before INTEGER := pg_temp.t_rows(rb);
BEGIN
  PERFORM pg_temp.t_expect_error('T2 cross-user insert, caller folder', 'authenticated', a,
    pg_temp.t_attach_sql(rb, a, pg_temp.t_path(a, rb, '1-cross.pdf')), '42501', 'row-level security');
  PERFORM pg_temp.t_expect_error('T2 cross-user insert, owner folder', 'authenticated', a,
    pg_temp.t_attach_sql(rb, a, pg_temp.t_path(b, rb, '1-cross.pdf')), '42501', 'row-level security');
  PERFORM pg_temp.t_assert(pg_temp.t_metadata(rb) = meta_before, 'T2 victim metadata unchanged');
  PERFORM pg_temp.t_assert(pg_temp.t_events(rb) = events_before, 'T2 no new workflow_events on the victim request');
  PERFORM pg_temp.t_assert(pg_temp.t_rows(rb) = rows_before, 'T2 no attachment row on the victim request');
  RAISE NOTICE 'PASS T2 cross-user insert rejected; victim metadata, events and rows unchanged';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T3 to T5: staff cannot attach to other users' requests; own requests work
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  meta_before JSONB := pg_temp.t_metadata(ra);
  events_before INTEGER := pg_temp.t_events(ra);
  staff UUID;
  label TEXT;
  own UUID;
BEGIN
  FOR staff, label IN SELECT * FROM (VALUES (pg_temp.t_rev(), 'reviewer'), (pg_temp.t_lead(), 'leadership'), (pg_temp.t_adm(), 'admin')) v LOOP
    PERFORM pg_temp.t_expect_error(format('T3-T5 %s cross-user insert', label), 'authenticated', staff,
      pg_temp.t_attach_sql(ra, staff, pg_temp.t_path(staff, ra, '1-staff.pdf')), '42501', 'row-level security');
    own := pg_temp.t_req(staff);
    PERFORM pg_temp.t_expect_rows(format('T3-T5 %s own-request insert', label), 'authenticated', staff,
      pg_temp.t_attach_sql(own, staff, pg_temp.t_path(staff, own, '1-own.pdf')), 1);
  END LOOP;
  PERFORM pg_temp.t_assert(pg_temp.t_metadata(ra) = meta_before AND pg_temp.t_events(ra) = events_before,
    'T3-T5 no side effects on the other user''s request');
  RAISE NOTICE 'PASS T3-T5 reviewer, leadership and admin denied on other users'' requests; own requests accepted';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T6 to T8: identity, namespace and anonymous checks
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  bad TEXT;
BEGIN
  PERFORM pg_temp.t_expect_error('T6 user_id of another user on their request', 'authenticated', a,
    pg_temp.t_attach_sql(rb, b, pg_temp.t_path(b, rb, '1-x.pdf')), '42501', 'row-level security');
  PERFORM pg_temp.t_expect_error('T6 user_id of another user on own request', 'authenticated', a,
    pg_temp.t_attach_sql(ra, b, pg_temp.t_path(b, ra, '1-x.pdf')), '42501', 'row-level security');

  FOREACH bad IN ARRAY ARRAY[
    pg_temp.t_path(b, ra, '1-x.pdf'),                     -- wrong first segment
    pg_temp.t_path(a, rb, '1-x.pdf'),                     -- wrong second segment
    a::TEXT || '/1-x.pdf',                                -- two segments
    pg_temp.t_path(a, ra, 'sub/1-x.pdf'),                 -- four segments
    pg_temp.t_path(a, ra, ''),                            -- empty file segment
    'prototype://' || ra::TEXT || '/1-x.pdf',             -- prototype-style path
    '/' || pg_temp.t_path(a, ra, '1-x.pdf'),              -- leading slash
    pg_temp.t_path(a, ra, '1-x.pdf') || '/',              -- trailing slash
    upper(a::TEXT) || '/' || ra::TEXT || '/1-x.pdf'       -- upper-case caller ID
  ] LOOP
    PERFORM pg_temp.t_expect_error(format('T7 namespace %s', bad), 'authenticated', a,
      pg_temp.t_attach_sql(ra, a, bad), '42501', 'row-level security');
  END LOOP;
  -- Upper-case request ID; only meaningful when the generated ID contains a letter.
  IF upper(ra::TEXT) <> ra::TEXT THEN
    PERFORM pg_temp.t_expect_error('T7 namespace upper-case request ID', 'authenticated', a,
      pg_temp.t_attach_sql(ra, a, a::TEXT || '/' || upper(ra::TEXT) || '/1-x.pdf'), '42501', 'row-level security');
  END IF;

  PERFORM pg_temp.t_expect_error('T8 anon insert', 'anon', NULL,
    pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '1-x.pdf')), '42501', 'permission denied');
  RAISE NOTICE 'PASS T6-T8 identity, namespace and anonymous inserts rejected';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T20 and T23: insert forms, anonymous SELECT, signed-in request list
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
BEGIN
  PERFORM pg_temp.t_expect_rows('T20 plain insert (application form, no RETURNING)', 'authenticated', a,
    pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '1-plain.pdf')), 1);
  PERFORM pg_temp.t_expect_rows('T20 insert with RETURNING', 'authenticated', a,
    pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '2-returning.pdf')) || ' RETURNING id', 1);

  PERFORM pg_temp.t_expect_error('T23 anon SELECT on request_attachments', 'anon', NULL,
    'SELECT count(*) FROM public.request_attachments', '42501', 'permission denied');
  -- The signed-in request list embeds request_attachments(count) (src/lib/requests-data.ts).
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, format(
    'SELECT (SELECT count(*) FROM public.request_attachments ra WHERE ra.request_id = fr.id) FROM public.financial_requests fr WHERE fr.id = %L', ra)) = 2,
    'T23 signed-in request-list attachment count');
  RAISE NOTICE 'PASS T20 plain and RETURNING inserts work for the owner; T23 anon SELECT denied, signed-in count works';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T9: visibility follows access to the parent request
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  staff UUID;
BEGIN
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '1-own.pdf')));
  -- A pre-existing cross-user row (as the defect allowed), seeded by the owner role.
  PERFORM pg_temp.t_exec(NULL, b, pg_temp.t_attach_sql(ra, b, pg_temp.t_path(b, ra, '1-legacy.pdf')));
  PERFORM pg_temp.t_exec('authenticated', b, pg_temp.t_attach_sql(rb, b, pg_temp.t_path(b, rb, '1-own.pdf')));

  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, pg_temp.t_visible_rows_sql(ra)) = 2, 'T9 request owner sees every row on their request');
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', b, pg_temp.t_visible_rows_sql(ra)) = 0, 'T9 uploader without request access sees nothing');
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, pg_temp.t_visible_rows_sql(rb)) = 0, 'T9 requester sees no rows on another user''s request');
  FOREACH staff IN ARRAY ARRAY[pg_temp.t_rev(), pg_temp.t_lead(), pg_temp.t_adm()] LOOP
    PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', staff, pg_temp.t_visible_rows_sql(ra)) = 2, 'T9 staff keep broad visibility');
  END LOOP;

  -- Simulated staff reassignment of request ownership (C-1), by the owner role.
  PERFORM pg_temp.t_exec(NULL, pg_temp.t_adm(), format('UPDATE public.financial_requests SET user_id = %L WHERE id = %L', b, ra));
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, pg_temp.t_visible_rows_sql(ra)) = 0, 'T9 former owner and uploader loses visibility');
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', b, pg_temp.t_visible_rows_sql(ra)) = 2, 'T9 new owner sees the request''s attachments');
  RAISE NOTICE 'PASS T9 visibility follows parent-request access; staff visibility preserved';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T10 and T11: deletion rules and audit-history preservation
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  own_path TEXT := pg_temp.t_path(a, ra, '1-own.pdf');
  legacy_path TEXT := pg_temp.t_path(b, ra, '1-legacy.pdf');
  staff UUID;
  new_events INTEGER;
  removed public.workflow_events;
BEGIN
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_attach_sql(ra, a, own_path, 'own.pdf'));
  PERFORM pg_temp.t_exec(NULL, b, pg_temp.t_attach_sql(ra, b, legacy_path, 'legacy.pdf'));

  PERFORM pg_temp.t_expect_rows('T10 other user cannot delete', 'authenticated', b,
    format('DELETE FROM public.request_attachments WHERE file_path = %L', own_path), 0);
  PERFORM pg_temp.t_expect_rows('T10 request owner cannot delete another user''s attachment', 'authenticated', a,
    format('DELETE FROM public.request_attachments WHERE file_path = %L', legacy_path), 0);
  FOREACH staff IN ARRAY ARRAY[pg_temp.t_rev(), pg_temp.t_lead(), pg_temp.t_adm()] LOOP
    PERFORM pg_temp.t_expect_rows('T10 staff, including admin (G1), cannot delete another user''s attachment', 'authenticated', staff,
      format('DELETE FROM public.request_attachments WHERE file_path IN (%L, %L)', own_path, legacy_path), 0);
  END LOOP;

  -- T11: snapshot every event, delete as the uploader, compare.
  CREATE TEMP TABLE t11_before ON COMMIT DROP AS
    SELECT e.id, md5(to_jsonb(e)::TEXT) AS digest FROM public.workflow_events e;
  PERFORM pg_temp.t_expect_rows('T10 uploader with request access deletes', 'authenticated', a,
    format('DELETE FROM public.request_attachments WHERE file_path = %L', own_path), 1);
  PERFORM pg_temp.t_assert(NOT EXISTS (
      SELECT 1 FROM t11_before b0 LEFT JOIN public.workflow_events e ON e.id = b0.id
      WHERE e.id IS NULL OR md5(to_jsonb(e)::TEXT) <> b0.digest),
    'T11 every earlier event, including attachment_added, is unchanged');
  SELECT count(*)::INTEGER INTO new_events FROM public.workflow_events e WHERE NOT EXISTS (SELECT 1 FROM t11_before b0 WHERE b0.id = e.id);
  SELECT e.* INTO removed FROM public.workflow_events e WHERE NOT EXISTS (SELECT 1 FROM t11_before b0 WHERE b0.id = e.id);
  PERFORM pg_temp.t_assert(new_events = 1 AND removed.event_type = 'attachment_removed' AND removed.actor_user_id = a AND removed.request_id = ra,
    'T11 exactly one new attachment_removed event, by the uploader');
  PERFORM pg_temp.t_assert(NOT has_table_privilege('authenticated', 'public.workflow_events', 'UPDATE')
    AND NOT has_table_privilege('authenticated', 'public.workflow_events', 'DELETE'), 'T11 authenticated cannot UPDATE or DELETE workflow_events');

  -- Uploader who has lost request access cannot delete.
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '2-own.pdf')));
  PERFORM pg_temp.t_exec(NULL, pg_temp.t_adm(), format('UPDATE public.financial_requests SET user_id = %L WHERE id = %L', b, ra));
  PERFORM pg_temp.t_expect_rows('T10 uploader without request access cannot delete', 'authenticated', a,
    format('DELETE FROM public.request_attachments WHERE file_path = %L', pg_temp.t_path(a, ra, '2-own.pdf')), 0);
  RAISE NOTICE 'PASS T10 deletion limited to the uploader with request access (no admin path); T11 audit history preserved';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T13: Storage policy logic (stand-in storage.objects)
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  rev UUID := pg_temp.t_rev();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  rr UUID := pg_temp.t_req(pg_temp.t_rev());
  own TEXT := pg_temp.t_path(a, ra, '1-own.pdf');
  bad TEXT;
  staff UUID;
BEGIN
  PERFORM pg_temp.t_expect_rows('T13 upload in own request namespace', 'authenticated', a, pg_temp.t_object_sql(own), 1);
  FOREACH bad IN ARRAY ARRAY[
    pg_temp.t_path(a, rb, '1-x.pdf'), pg_temp.t_path(b, ra, '1-x.pdf'), a::TEXT || '/1-x.pdf',
    pg_temp.t_path(a, ra, 'sub/1-x.pdf'), pg_temp.t_path(a, ra, ''),
    '/' || pg_temp.t_path(a, ra, '1-x.pdf'), pg_temp.t_path(a, ra, '1-x.pdf') || '/',
    upper(a::TEXT) || '/' || ra::TEXT || '/1-x.pdf'
  ] LOOP
    PERFORM pg_temp.t_expect_error(format('T13 upload rejected %s', bad), 'authenticated', a, pg_temp.t_object_sql(bad), '42501', 'row-level security');
  END LOOP;
  IF upper(ra::TEXT) <> ra::TEXT THEN
    PERFORM pg_temp.t_expect_error('T13 upload rejected with upper-case request ID', 'authenticated', a,
      pg_temp.t_object_sql(a::TEXT || '/' || upper(ra::TEXT) || '/1-x.pdf'), '42501', 'row-level security');
  END IF;
  PERFORM pg_temp.t_expect_error('T13 other bucket has no upload policy', 'authenticated', a,
    pg_temp.t_object_sql(pg_temp.t_path(a, ra, '1-x.pdf'), 'other-bucket'), '42501', 'row-level security');
  PERFORM pg_temp.t_expect_error('T13 reviewer cannot upload under another user''s request', 'authenticated', rev,
    pg_temp.t_object_sql(pg_temp.t_path(rev, ra, '1-x.pdf')), '42501', 'row-level security');
  PERFORM pg_temp.t_expect_rows('T13 reviewer uploads to own request', 'authenticated', rev, pg_temp.t_object_sql(pg_temp.t_path(rev, rr, '1-own.pdf')), 1);

  PERFORM pg_temp.t_expect_rows('T13 no in-place overwrite (G3)', 'authenticated', a,
    format('UPDATE storage.objects SET name = name WHERE name = %L', own), 0);

  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, format('SELECT count(*) FROM storage.objects WHERE name = %L', own)) = 1, 'T13 owner reads own object');
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', b, format('SELECT count(*) FROM storage.objects WHERE name = %L', own)) = 0, 'T13 other requester cannot read');
  FOREACH staff IN ARRAY ARRAY[pg_temp.t_rev(), pg_temp.t_lead(), pg_temp.t_adm()] LOOP
    PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', staff, format('SELECT count(*) FROM storage.objects WHERE name = %L', own)) = 1, 'T13 staff read preserved');
  END LOOP;

  PERFORM pg_temp.t_expect_rows('T13 other requester cannot delete', 'authenticated', b, format('DELETE FROM storage.objects WHERE name = %L', own), 0);
  FOREACH staff IN ARRAY ARRAY[pg_temp.t_rev(), pg_temp.t_lead(), pg_temp.t_adm()] LOOP
    PERFORM pg_temp.t_expect_rows('T13 staff, including admin (G1), cannot delete another user''s object', 'authenticated', staff,
      format('DELETE FROM storage.objects WHERE name = %L', own), 0);
  END LOOP;
  PERFORM pg_temp.t_expect_rows('T13 uploader with request access deletes', 'authenticated', a, format('DELETE FROM storage.objects WHERE name = %L', own), 1);
  RAISE NOTICE 'PASS T13 Storage policy logic (stand-in): namespace, ownership, no overwrite, staff read, uploader-only delete';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T22: metadata and Storage decisions agree
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  rev UUID := pg_temp.t_rev();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  rr UUID := pg_temp.t_req(pg_temp.t_rev());
  c RECORD;
  meta_ok BOOLEAN;
  object_ok BOOLEAN;
  checked INTEGER := 0;
BEGIN
  FOR c IN
    SELECT * FROM (VALUES
      (a,   ra, pg_temp.t_path(a, ra, '9-agree.pdf'),     TRUE),
      (a,   rb, pg_temp.t_path(a, rb, '9-agree.pdf'),     FALSE),
      (a,   ra, pg_temp.t_path(b, ra, '9-agree.pdf'),     FALSE),
      (a,   ra, a::TEXT || '/9-agree.pdf',                FALSE),
      (a,   ra, pg_temp.t_path(a, ra, 'sub/9-agree.pdf'), FALSE),
      (a,   ra, pg_temp.t_path(a, ra, ''),                FALSE),
      (rev, ra, pg_temp.t_path(rev, ra, '9-agree.pdf'),   FALSE),
      (rev, rr, pg_temp.t_path(rev, rr, '9-agree.pdf'),   TRUE)
    ) AS v(caller, request, path, expected)
  LOOP
    meta_ok := pg_temp.t_succeeds('authenticated', c.caller, pg_temp.t_attach_sql(c.request, c.caller, c.path));
    object_ok := pg_temp.t_succeeds('authenticated', c.caller, pg_temp.t_object_sql(c.path));
    PERFORM pg_temp.t_assert(meta_ok = object_ok AND meta_ok = c.expected,
      format('T22 agreement for %s (metadata %s, storage %s, expected %s)', c.path, meta_ok, object_ok, c.expected));
    checked := checked + 1;
  END LOOP;
  RAISE NOTICE 'PASS T22 metadata and Storage decisions agree in % cases', checked;
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T24 to T26: characterization of accepted residual risks
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  ghost TEXT := pg_temp.t_path(a, ra, '1-ghost.pdf');
BEGIN
  -- G8-c: a metadata row without a Storage object is accepted on the caller's own request.
  PERFORM pg_temp.t_expect_rows('T24 metadata without a Storage object (accepted residual risk)', 'authenticated', a,
    pg_temp.t_attach_sql(ra, a, ghost, 'ghost.pdf', 777), 1);
  PERFORM pg_temp.t_assert(NOT EXISTS (SELECT 1 FROM storage.objects WHERE name = ghost), 'T24 no Storage object exists');
  PERFORM pg_temp.t_assert((pg_temp.t_metadata(ra) ->> 'attachmentCount')::INTEGER = 1, 'T24 F4 counts the phantom row');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM public.workflow_events WHERE request_id = ra AND event_type = 'attachment_added'
    AND metadata ->> 'fileName' = 'ghost.pdf'), 'T24 W2 records attachment_added for the missing object');
  RAISE NOTICE 'CHARACTERIZED T24 (G8-c residual risk): own-request metadata without an object is accepted; F4 counts it (attachmentCount = 1); W2 records attachment_added for a nonexistent object';
END;
$$;
ROLLBACK;

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  p1 TEXT := pg_temp.t_path(a, ra, '2-doc.pdf');
  p2 TEXT := pg_temp.t_path(a, ra, '3-doc.pdf');
  added_before TEXT;
  events_mid INTEGER;
BEGIN
  -- (a) row deleted, object kept.
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_object_sql(p1));
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_attach_sql(ra, a, p1, 'doc2.pdf'));
  SELECT md5(to_jsonb(e)::TEXT) INTO added_before FROM public.workflow_events e WHERE request_id = ra AND event_type = 'attachment_added' AND metadata ->> 'fileName' = 'doc2.pdf';
  PERFORM pg_temp.t_exec('authenticated', a, format('DELETE FROM public.request_attachments WHERE file_path = %L', p1));
  PERFORM pg_temp.t_assert((SELECT md5(to_jsonb(e)::TEXT) FROM public.workflow_events e WHERE request_id = ra AND event_type = 'attachment_added' AND metadata ->> 'fileName' = 'doc2.pdf') = added_before,
    'T25a attachment_added unchanged after row deletion');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM public.workflow_events WHERE request_id = ra AND event_type = 'attachment_removed' AND metadata ->> 'fileName' = 'doc2.pdf'), 'T25a attachment_removed recorded');
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, format('SELECT count(*) FROM storage.objects WHERE name = %L', p1)) = 1, 'T25a object remains and is readable');

  -- (b) object deleted, row kept.
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_object_sql(p2));
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_attach_sql(ra, a, p2, 'doc3.pdf'));
  events_mid := pg_temp.t_events(ra);
  PERFORM pg_temp.t_expect_rows('T25b uploader deletes the object only', 'authenticated', a, format('DELETE FROM storage.objects WHERE name = %L', p2), 1);
  PERFORM pg_temp.t_assert(pg_temp.t_events(ra) = events_mid, 'T25b no event for object-only deletion');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM public.request_attachments WHERE file_path = p2)
    AND (pg_temp.t_metadata(ra) ->> 'attachmentCount')::INTEGER = 1, 'T25b dangling row remains and is still counted');
  RAISE NOTICE 'CHARACTERIZED T25 deletion states (no workflow introduced): row-only deletion leaves the object readable and records attachment_removed with attachment_added unchanged; object-only deletion leaves a counted dangling row and records no event';
END;
$$;
ROLLBACK;

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  service_ok BOOLEAN;
  owner_ok BOOLEAN;
  bypass BOOLEAN;
BEGIN
  SELECT rolbypassrls INTO bypass FROM pg_roles WHERE rolname = 'service_role';
  service_ok := pg_temp.t_succeeds('service_role', a, pg_temp.t_attach_sql(rb, a, pg_temp.t_path(a, rb, '1-svc.pdf')));
  owner_ok := pg_temp.t_succeeds(NULL, a, pg_temp.t_attach_sql(rb, a, pg_temp.t_path(a, rb, '1-own.pdf')));
  RAISE NOTICE 'CHARACTERIZED T26 privileged roles (residual risk, plan 3.3): service_role BYPASSRLS = %, service_role cross-user insert succeeded = %, owner cross-user insert succeeded = %', bypass, service_ok, owner_ok;
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T27: AA-4 timing is not enforced in the database (U-4, characterization)
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  meta_ok BOOLEAN;
  object_ok BOOLEAN;
BEGIN
  -- Reach 'approved' the way the status guard requires: a completed final stage
  -- for the current workflow revision, then a trusted (owner-role) status change.
  PERFORM pg_temp.t_exec(NULL, pg_temp.t_adm(), format(
    'INSERT INTO public.approval_stage_tracking (request_id, workflow_revision, stage_order, queue_id, stage_name, started_at, duration_hours, deadline_at, status, completed_at)
     SELECT id, workflow_revision, 1, %L, %L, now(), 72, now() + interval ''72 hours'', %L, now() FROM public.financial_requests WHERE id = %L',
    'department_budget', 'Department Budget Reviewer', 'completed', ra));
  PERFORM pg_temp.t_exec(NULL, pg_temp.t_adm(), format('UPDATE public.financial_requests SET status = %L WHERE id = %L', 'approved', ra));
  PERFORM pg_temp.t_assert((SELECT status::TEXT FROM public.financial_requests WHERE id = ra) = 'approved', 'T27 fixture request is approved');

  meta_ok := pg_temp.t_succeeds('authenticated', a, pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '1-late.pdf')));
  object_ok := pg_temp.t_succeeds('authenticated', a, pg_temp.t_object_sql(pg_temp.t_path(a, ra, '1-late.pdf')));
  RAISE NOTICE 'CHARACTERIZED T27 (U-4 unresolved): owner upload to an approved request: metadata insert succeeded = %, Storage insert succeeded = %. AA-4 is enforced by the application flow only, not by the database', meta_ok, object_ok;
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T28: Storage deletion after the uploader loses access to the request
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  obj TEXT := pg_temp.t_path(a, ra, '1-before-transfer.pdf');
BEGIN
  PERFORM pg_temp.t_expect_rows('T28 uploader stores an object', 'authenticated', a, pg_temp.t_object_sql(obj), 1);
  -- Simulated staff reassignment of request ownership (C-1), by the owner role.
  PERFORM pg_temp.t_exec(NULL, pg_temp.t_adm(), format('UPDATE public.financial_requests SET user_id = %L WHERE id = %L', b, ra));
  PERFORM pg_temp.t_expect_rows('T28 former owner cannot delete the object after losing access', 'authenticated', a,
    format('DELETE FROM storage.objects WHERE name = %L', obj), 0);
  PERFORM pg_temp.t_expect_rows('T28 new owner cannot delete another user''s object', 'authenticated', b,
    format('DELETE FROM storage.objects WHERE name = %L', obj), 0);
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', b, format('SELECT count(*) FROM storage.objects WHERE name = %L', obj)) = 1,
    'T28 new owner can read the object');
  PERFORM pg_temp.t_assert(pg_temp.t_scalar('authenticated', a, format('SELECT count(*) FROM storage.objects WHERE name = %L', obj)) = 0,
    'T28 former owner can no longer read the object');
  RAISE NOTICE 'PASS T28 Storage policy logic (stand-in): uploader who lost request access can neither delete nor read the object; new owner can read but not delete it';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T29: staff "copy" of another user's object at the policy level (characterization)
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  rev UUID := pg_temp.t_rev();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rr UUID := pg_temp.t_req(pg_temp.t_rev());
  source_path TEXT := pg_temp.t_path(a, ra, '1-source.pdf');
  can_read BOOLEAN;
  copy_own BOOLEAN;
  copy_other BOOLEAN;
BEGIN
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_object_sql(source_path));
  -- A Storage copy needs read access to the source and insert access to the
  -- destination. Modelled here as the two policy decisions; the Storage API's
  -- copy implementation is not exercised (T18).
  can_read := pg_temp.t_scalar('authenticated', rev, format('SELECT count(*) FROM storage.objects WHERE name = %L', source_path)) = 1;
  copy_own := pg_temp.t_succeeds('authenticated', rev, pg_temp.t_object_sql(pg_temp.t_path(rev, rr, '1-source.pdf')));
  copy_other := pg_temp.t_succeeds('authenticated', rev, pg_temp.t_object_sql(pg_temp.t_path(rev, ra, '1-source.pdf')));
  PERFORM pg_temp.t_assert(NOT copy_other, 'T29 staff cannot place a copy under another user''s request');
  RAISE NOTICE 'CHARACTERIZED T29 (policy level only): reviewer can read another user''s object = %, can create an object in the reviewer''s own request namespace = %, can create one under the other user''s request = %. Real Storage API copy behaviour requires T18', can_read, copy_own, copy_other;
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T14 and structure: privileges, policies, triggers
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  priv TEXT;
BEGIN
  FOREACH priv IN ARRAY ARRAY['SELECT', 'INSERT', 'DELETE'] LOOP
    PERFORM pg_temp.t_assert(has_table_privilege('authenticated', 'public.request_attachments', priv), format('T14 authenticated keeps %s', priv));
  END LOOP;
  FOREACH priv IN ARRAY ARRAY['UPDATE', 'TRUNCATE', 'TRIGGER', 'REFERENCES', 'MAINTAIN'] LOOP
    PERFORM pg_temp.t_assert(NOT has_table_privilege('authenticated', 'public.request_attachments', priv), format('T14 authenticated lacks %s', priv));
  END LOOP;
  FOREACH priv IN ARRAY ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'TRIGGER', 'REFERENCES', 'MAINTAIN'] LOOP
    PERFORM pg_temp.t_assert(NOT has_table_privilege('anon', 'public.request_attachments', priv), format('T14/T23 anon lacks %s', priv));
    PERFORM pg_temp.t_assert(has_table_privilege('service_role', 'public.request_attachments', priv), format('T14 service_role unchanged: %s', priv));
  END LOOP;

  PERFORM pg_temp.t_assert((SELECT count(*) FROM pg_policy WHERE polrelid = 'public.request_attachments'::regclass) = 3
    AND NOT EXISTS (SELECT 1 FROM pg_policy WHERE polrelid = 'public.request_attachments'::regclass AND polcmd IN ('w', '*')),
    'request_attachments has exactly INSERT, SELECT and DELETE policies');
  PERFORM pg_temp.t_assert(NOT EXISTS (SELECT 1 FROM pg_policy WHERE polrelid = 'storage.objects'::regclass AND polcmd IN ('w', '*')),
    'storage.objects has no UPDATE policy (G3)');
  PERFORM pg_temp.t_assert(NOT EXISTS (SELECT 1 FROM pg_policy WHERE polrelid IN ('public.request_attachments'::regclass, 'storage.objects'::regclass)
    AND polname IN ('Users can add attachments to own requests', 'Users can view permitted attachments', 'Users can remove own attachments',
                    'Users can view permitted request files', 'Users can upload own request files', 'Users can update own request files', 'Users can delete own request files')),
    'previous policies are gone');
  PERFORM pg_temp.t_assert((SELECT bool_and(t.tgenabled = 'O' AND p.prosecdef) FROM pg_trigger t JOIN pg_proc p ON p.oid = t.tgfoid
    WHERE t.tgrelid = 'public.request_attachments'::regclass AND t.tgname IN ('f4_sync_attachment_metadata', 'f5_log_request_attachment'))
    AND (SELECT count(*) FROM pg_trigger WHERE tgrelid = 'public.request_attachments'::regclass AND tgname IN ('f4_sync_attachment_metadata', 'f5_log_request_attachment')) = 2,
    'F4 and W2 triggers unchanged: enabled, SECURITY DEFINER');
  RAISE NOTICE 'PASS T14 privilege matrix and policy/trigger structure';
END;
$$;
ROLLBACK;

-- ------------------------------------------------------------
-- T21: existing-record assessment queries against synthetic data
-- ------------------------------------------------------------

BEGIN;
DO $$
DECLARE
  a UUID := pg_temp.t_a();
  b UUID := pg_temp.t_b();
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rb UUID := pg_temp.t_req(pg_temp.t_b());
BEGIN
  -- Control: conforming row with its object.
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_object_sql(pg_temp.t_path(a, ra, '1-control.pdf')));
  PERFORM pg_temp.t_exec('authenticated', a, pg_temp.t_attach_sql(ra, a, pg_temp.t_path(a, ra, '1-control.pdf'), 'control.pdf'));
  -- Synthetic anomalies, seeded by the owner role.
  PERFORM pg_temp.t_exec(NULL, b, pg_temp.t_attach_sql(ra, b, pg_temp.t_path(b, ra, '1-legacy.pdf'), 'legacy.pdf'));
  PERFORM pg_temp.t_exec(NULL, a, pg_temp.t_attach_sql(ra, a, ra::TEXT || '/old-shape.pdf', 'old-shape.pdf'));
  PERFORM pg_temp.t_exec(NULL, a, pg_temp.t_object_sql(pg_temp.t_path(a, ra, '1-orphan.pdf')));
  PERFORM pg_temp.t_exec(NULL, NULL, format(
    'UPDATE public.financial_requests SET metadata = metadata || ''{"attachmentCount": 5}''::JSONB WHERE id = %L', rb));
END;
$$;
CREATE TEMP TABLE t21_counts ON COMMIT DROP AS
  SELECT (SELECT count(*) FROM public.request_attachments) AS rows, (SELECT count(*) FROM public.workflow_events) AS events,
         (SELECT count(*) FROM storage.objects) AS objects;
\ir f20_attachment_existing_record_assessment.sql
DO $$
DECLARE
  ra UUID := pg_temp.t_req(pg_temp.t_a());
  rb UUID := pg_temp.t_req(pg_temp.t_b());
  control UUID := (SELECT id FROM public.request_attachments WHERE file_name = 'control.pdf');
  legacy UUID := (SELECT id FROM public.request_attachments WHERE file_name = 'legacy.pdf');
  old_shape UUID := (SELECT id FROM public.request_attachments WHERE file_name = 'old-shape.pdf');
BEGIN
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE signal = 'uploader_differs_from_request_owner' AND attachment_id = legacy), 'T21 detects uploader/owner mismatch');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE signal = 'path_outside_uploader_request_namespace' AND attachment_id = old_shape), 'T21 detects nonconforming path');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE signal = 'attachment_added_actor_differs_from_current_request_owner' AND attachment_id = legacy), 'T21 detects event actor mismatch');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE signal = 'metadata_row_without_storage_object' AND attachment_id = legacy), 'T21 detects row without object');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE signal = 'storage_object_without_metadata_row' AND request_id = ra), 'T21 detects object without row');
  PERFORM pg_temp.t_assert(EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE signal = 'attachment_count_differs_from_rows' AND request_id = rb), 'T21 detects count mismatch');
  PERFORM pg_temp.t_assert(NOT EXISTS (SELECT 1 FROM f20_attachment_assessment WHERE attachment_id = control), 'T21 conforming control row is not flagged');
  PERFORM pg_temp.t_assert((SELECT bool_and(possible_explanations <> '') FROM f20_attachment_assessment), 'T21 every signal carries possible explanations');
  PERFORM pg_temp.t_assert((SELECT rows = (SELECT count(*) FROM public.request_attachments) AND events = (SELECT count(*) FROM public.workflow_events)
    AND objects = (SELECT count(*) FROM storage.objects) FROM t21_counts), 'T21 assessment changes nothing');
  RAISE NOTICE 'PASS T21 assessment detects each synthetic signal, flags no control row and changes nothing';
END;
$$;
ROLLBACK;

\echo 'F20 attachment authorization verification passed.'
