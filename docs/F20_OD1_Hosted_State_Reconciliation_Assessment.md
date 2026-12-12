# F20 OD-1: Hosted-State and Migration Reconciliation Assessment (2026-12-12)

**Status:** Assessment record only. It supplements, and does not replace or amend, the owner-approved OD-1 decision recorded in `docs/F20_Event_Ordering_Design.md` (section 12, OD-1 row; section 13, prerequisite 14). It makes no owner decision of its own. Apart from recording the two owner-confirmed baseline decisions in section 6.1, it approves no migration disposition, and it authorizes no implementation, migration, SQL, database change, hosted change, test, verification run or deployment.
**Date of hosted observations:** 2026-12-12. The project owner manually ran read-only queries Q0 to Q10 in Lovable SQL Editor and supplied the results. The owner subsequently ran, in the same way, the detailed policy queries Q4a–Q4c and Q5a–Q5e, a follow-up read-only query on `supabase_migrations.schema_migrations`, a final read-only content comparison on the same table (section 3.1.1), and a read-only hash comparison on `drizzle.__drizzle_migrations` (section 3.1.2), and supplied those results; their execution date is not recorded in the supplied results. Claude did not access the hosted database or execute SQL.
**Repository basis:** working tree of branch `docs/f20-audit-design-records` as inspected on 2026-12-12 (`drizzle/migrations`, `drizzle/migrations/meta/_journal.json`, `drizzle.config.ts`, `supabase/migrations`, `src/`).
**Relationship to OD-1:** OD-1 remains as recorded. Drizzle/Lovable (`drizzle/migrations`, configured in `drizzle.config.ts`) remains the authoritative migration path for F20 deployment design. Explicit reconciliation of the two histories remains a prerequisite before implementation. The FU70 baseline row remains a disposable-verification baseline only. Prerequisite 14 is unchanged. The two migration histories remain **unreconciled**.

Labels used throughout:

| Label | Meaning |
|---|---|
| **H** | Owner-supplied hosted observation: Q0 to Q10, manually executed by the project owner in Lovable SQL Editor on 2026-12-12; the follow-up read-only queries Q4a–Q4c, Q5a–Q5e, the `schema_migrations` follow-up, the final `schema_migrations` content comparison and the `__drizzle_migrations` hash comparison, also run manually by the owner; or an earlier owner-supplied read-only observation where stated. These are catalog observations, not runtime tests. Not independently obtained by Claude |
| **R** | Repository evidence: migration files, hashes, journal entries, trigger definitions, application call sites and other locally inspected repository facts |
| **A** | Previously approved owner decision, with its original scope |
| **I** | Inference: an interpretation not directly established by the hosted query results |
| **U** | Unresolved: an outstanding evidence gap or owner decision |
| **Doc-PG** | PostgreSQL documentation read during the investigation |

## 1. Executive summary

**What the owner-supplied Q0–Q10 results establish** (within the limits of name-based catalog inspection):

- The hosted public schema contains the inspected baseline relations and objects attributable to portions of the Drizzle 0000–0011 migration history. The Q0–Q10 results do not establish that every migration-defined object or effect is present, or that the hosted migration files match the repository files byte-for-byte.
- No F16, W5, W6, F19 guard or provenance, F21, F22, F4, F24, F20 attachment-function or D340 objects were found under the inspected names and patterns.
- Each of the 12 hosted Drizzle history rows (IDs 1–12) records a `hash` equal to the raw-file SHA-256 of the corresponding repository migration `0000`–`0011` and a `created_at` equal to that migration's journal `when`. All twelve were compared individually, with no mismatch, missing value or duplicate. Under the standard Drizzle SHA-256 convention, which is not verified from the project's own runner, this strongly establishes that the hosted history records the repository migrations `0000`–`0011` as applied. The tracking table stores hashes, not SQL text (section 3.1.2).
- The hosted body hashes of `has_role`, `is_admin_or_reviewer` and `guard_financial_request_status` match the **Drizzle** definitions, not the Supabase baseline or F21 versions.
- The Drizzle status guard is present, attached and enabled.
- The legacy F6 inline-linking trigger is present, attached and enabled.
- The follow-up policy queries show that the hosted RLS and storage policy expressions correspond, by meaning, to the Supabase baseline (`profiles`, `user_roles`, `financial_requests`, `request_attachments`, permissive `workflow_events`, and the four `storage.objects` policies) and to Drizzle (`request_links`, the restrictive `workflow_events` policies, F5, F6, F10, F11). The F16 policy fixes, the F13 audit-history policy and all six F20 attachment authorization replacement policies are absent (section 3.5).
- The full SQL recorded in the two `supabase_migrations.schema_migrations` rows matches the corresponding repository baseline files by equal byte length and MD5. This is a strong practical content-equivalence check, not a mathematical proof against hash collisions. Why the hosted version strings differ from the filename timestamps remains unknown (section 3.1.1).

**What they do not establish:**

- That the hosted database is reconciled. The migration histories remain unreconciled.
- That the current hosted objects all reflect the recorded Drizzle migrations. Matching history hashes show what the history recorded as applied, not the current definition of every migration-defined object (section 3.1.2).
- The complete hosted SQL of any Drizzle migration. The Drizzle tracking table stores hashes, not SQL text, and no hosted Drizzle SQL was retrieved or compared.
- That every migration effect remains intact.
- The exact source version of F10/F11 and other un-hashed functions.
- Effective row access where RLS applies.
- Runtime behaviour. The policy results describe catalog configuration only; no access path was exercised.
- Why the tracked baseline versions differ from the repository filename timestamps, or how those versions were assigned. Content correspondence does not answer this.
- Absence of equivalent functionality under other names or schemas.

**Principal reconciliation risks:**

1. Legacy F6 inline linking pre-empts approved OD-2/LD-1 linking.
2. Broad table-level grants to `anon` and `authenticated`, including confirmed TRUNCATE grants, which RLS does not govern. Reachability depends on the connection path.
3. `authenticated` direct `workflow_events` inserts are restricted only for `record_linked` (catalog configuration; not runtime-tested).
4. The hosted `request_attachments` and `storage.objects` policies are the baseline definitions that the F20 attachment remediation replaces; that remediation is implemented locally but not deployed (catalog configuration; not runtime-tested).
5. Application code calls F16/F19 RPCs that were not found on the hosted database.
6. Supabase tracking versions do not match the repository baseline filenames. The recorded SQL content matches the files by byte length and MD5, but how the versions were assigned is unknown.
7. Two incompatible trust models: F19 owner-equals-trust and Drizzle role/session-based.

## 2. Evidence classification

| Class | Content |
|---|---|
| **H** | Q0–Q10, manually executed by the project owner as read-only queries on 2026-12-12; the follow-up read-only queries Q4a–Q4c, Q5a–Q5e, the `schema_migrations` follow-up, the final `schema_migrations` content comparison and the `__drizzle_migrations` hash comparison (section 3.1.2), also run manually by the owner. Claude did not access the hosted database. Earlier owner-supplied read-only observations used below are marked as such and are outside these queries |
| **R** | Drizzle journal entries 0–11 and their `when` values (`drizzle/migrations/meta/_journal.json`); SHA-256 of the repository migration files (section 3.1); search_path clauses (`drizzle/migrations/0009_f10_reviewer_notifications.sql:2,67,111,139`; `0010_admin_request_status_management.sql:5`; `0011_admin_self_review_start_review.sql:3,36`; `0001_f11_requester_status_notifications.sql:22`); baseline policies (`supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:117-218`); second baseline file revokes (`supabase/migrations/20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql:1-7`); `0000_f12_restore_self_scoped_authorization_helpers.sql:30-33` grants; `0005_f6_activity_privacy_exact_dismissal_and_symmetric_audit.sql:12-26` restrictive policies; function body hashes (section 3.3); application RPC call sites (`src/lib/workflow/initialize-workflow.ts:165,250`; `src/lib/workflow/run-initialize-workflow.ts:76-78`; `src/lib/workflow/record-approval-decision.ts:49`); F56 route (`src/routes/api/public/f56-recovery.ts:22-29`) |
| **A** | OD-1; OD-2 Q1, Q2 and the initiation guarantee; OD-4 Decisions 1–3; U11 clarifications; LD-1; D340 and provenance clarifications; U13 RA-1 to RA-9; U22. Preserved as recorded in `docs/F20_Event_Ordering_Design.md`, `docs/F20_4D_Serialization_Design.md` and related records; none authorizes implementation |
| **I** | Marked inline |
| **U** | Section 6 and the evidence gaps in section 7 |

## 3. Hosted-state inventory

### 3.1 Q0, Q0a, Q0b: version and migration history

- (H) PostgreSQL 17.6. Both `drizzle.__drizzle_migrations` and `supabase_migrations.schema_migrations` exist.
- (H) Drizzle history: 12 rows, IDs 1–12, each with a SHA-256 hash and millisecond `created_at`. Q0 supplied approximate ranges only. The exact values were supplied in the subsequent hash comparison (section 3.1.2).
- (R) Journal `when` values: idx 0 `1794977880135`, idx 1 `1794982082066`, idx 2 `1794982444411`; idx 3 `1796417636464` through idx 11 `1796430998199`.
- (H, R) **`0000`–`0011`: hash comparison closed.** Each hosted row `id = n` matches journal entry `idx = n − 1` exactly in both `hash` (raw-file SHA-256) and `created_at` (`when`), individually verified for all twelve rows (section 3.1.2). That Drizzle records a SHA-256 of each migration file's SQL text is from knowledge of drizzle-kit, not verified from the project's own runner implementation. Recorded history is distinct from verified object definitions: the match does not prove that every migration effect remains intact. Repository values (R):

| Migration | SHA-256 of repository file |
|---|---|
| `0000` | `14b522dffed0cc52b44e1ecba352b75d1e5378aa3b75809703251f111ba87881` |
| `0001` | `596da9d656a1ce418c81751ba998b65390fd837dc01126c407954cee43ac779c` |
| `0002` | `cfb1c5f39a1dd0352dc002651ba03f31c6ba32647755ac0e6f3e2d798324b3e9` |
| `0003` | `c5504bc26548294744f7b10e03264898b2faddd4135381ae77ff2a525940b3a2` |
| `0004` | `8927f84afb8f1f8f5b20f376c681b274dbc3f8b52ba51c64b4ca7b7713204cf4` |
| `0005` | `aa0424b91ca4f5e1c0600440fdddaf93e13839727713340e979de5ca86abfd3b` |
| `0006` | `174dedfd504b24dc249b8f8b97786b01b0f1352683c6906417e20e9aaf609150` |
| `0007` | `b1f9a341b3c2c7c0f10885cbd863d276aaf63f451e58bae851ba35e95292ca71` |
| `0008` | `8c9ac28998d41c894384985b804e86a029d2fb0087e57fbb5adf9f54383f7bb5` |
| `0009` | `0d1a0af9b46b7ed1d5f91a62ee3237ee71bca629dcfbd929718b1aec059c9462` |
| `0010` | `7da5fa077ad5c41508c378f798a58c678d308d7e7109131a45f6c9700c7b7c5a` |
| `0011` | `c2f82bd3948dc7ec4dc8988202727d99e2efdacc9c59d04eb9f439e4ae6c3608` |

- (H) Supabase history: versions `20260428002920` and `20260428002942`. (R) Repository baseline files are `20260428002922_…` and `20260428002943_…`, which differ by 2 s and 1 s. (I) The tracked versions do not match the repository filenames exactly. These tracking rows do not independently prove that all migration effects remain present. Section 3.1.1 records the follow-up investigation.

#### 3.1.1 Tracked-version investigation

**Hosted follow-up (H).** A read-only query on `supabase_migrations.schema_migrations` returned, for each row, the non-`statements` columns, the number of elements in `statements`, and the beginning of the first and last element:

| Hosted version | `created_by` | `name` | `idempotency_key` | Elements in `statements` | Recorded SQL begins |
|---|---|---|---|---|---|
| `20260428002920` | `apikey@lovable.dev` | empty string | null | 1 | `CREATE TYPE public.app_role AS ENUM ('admin', 'reviewer', 'leadership', 'request…` |
| `20260428002942` | `apikey@lovable.dev` | empty string | null | 1 | `REVOKE ALL ON FUNCTION public.has_role(UUID, public.app_role) FROM PUBLIC;` followed by further revoke SQL |

Each row reports a single array element in `statements`. The first- and last-element excerpts therefore refer to the same element and are not separate SQL statements.

**Repository and Git evidence (R).**

| File | Size | SHA-256 | Begins | Introduced |
|---|---|---|---|---|
| `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql` | 229 lines, 8,322 bytes | `276aad334d80b9d13033e804cbad9ff07cd6d8164b373d42d118d0bf49cc0d18` | `CREATE TYPE public.app_role AS ENUM ('admin', 'reviewer', 'leadership', 'requester');` | commit `c174ea1`, `2026-04-28T00:29:26+00:00`, `gpt-engineer-app[bot]`, together with `src/integrations/supabase/types.ts` and `src/routeTree.gen.ts` |
| `20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql` | 6 lines, 445 bytes | `f587090c6e3fe59c5e3688457f86423648eb80a256d08092706466cb5650ef24` | `REVOKE ALL ON FUNCTION public.has_role(UUID, public.app_role) FROM PUBLIC;` | commit `89039f9`, `2026-04-28T00:29:47+00:00`, `gpt-engineer-app[bot]` |

- Each file has a single commit in its history: no rename, copy, deletion or replacement. No path in the repository history ever used the hosted version strings `20260428002920` or `20260428002942`, and no tracked file references them.
- `supabase/config.toml` contains only `project_id` and `[experimental] stack = true`; no repository document describes how hosted Supabase migration versions are assigned or recorded.
- Observed ordering, in both cases: hosted version, then filename timestamp, then commit time (`00:29:20` / `00:29:22` / `00:29:26`; `00:29:42` / `00:29:43` / `00:29:47`). This is an observation only.

**Interim conclusion (before the content comparison).** On the evidence above, the hosted rows were consistent with the repository baseline files based on their recorded SQL prefixes, and exact correspondence remained unverified. The final comparison below supersedes that qualification.

**Repository file characteristics (R).** Both files are ASCII only, with no carriage returns, no byte-order mark and no trailing newline, so their character count equals their byte count and whitespace trimming does not change their MD5:

| File | Bytes | MD5 of raw file |
|---|---:|---|
| `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql` | 8322 | `6b705c6abc6e01477ac4918b03722b80` |
| `20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql` | 445 | `697f8713f31f664d9eff63aaad5cbfdd` |

**Final content comparison (H; subsequent owner-supplied read-only query).** The owner ran the following query manually in Lovable SQL Editor:

```sql
BEGIN; SET TRANSACTION READ ONLY;
SELECT version,
       array_length(statements, 1)                          AS n_elements,
       octet_length(statements[1])                          AS bytes,
       md5(statements[1])                                   AS md5_exact,
       md5(btrim(statements[1], E' \t\r\n'))                AS md5_trimmed,
       (statements[1] LIKE E'%\r%')                         AS has_cr
FROM supabase_migrations.schema_migrations
WHERE version IN ('20260428002920','20260428002942')
ORDER BY version;
ROLLBACK;
```

Both rows returned exactly one `statements` array element. The comparison hashes that element directly, not a text rendering of the array.

| Hosted version | Corresponding repository file | Hosted bytes | Hosted MD5 exact | Hosted MD5 trimmed | Has CR | Repository bytes | Repository MD5 |
|---|---|---:|---|---|---|---:|---|
| `20260428002920` | `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql` | 8322 | `6b705c6abc6e01477ac4918b03722b80` | `6b705c6abc6e01477ac4918b03722b80` | false | 8322 | `6b705c6abc6e01477ac4918b03722b80` |
| `20260428002942` | `20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql` | 445 | `697f8713f31f664d9eff63aaad5cbfdd` | `697f8713f31f664d9eff63aaad5cbfdd` | false | 445 | `697f8713f31f664d9eff63aaad5cbfdd` |

**Conclusion.**

- **Content.** The full SQL recorded in each hosted row matches the corresponding repository file by equal byte length and equal MD5 of the exact stored content; the trimmed MD5 is identical, and no carriage return is present. This is a strong practical content-equivalence check. It is not a mathematical proof against hash collisions.
- **Version assignment.** Content correspondence does not explain why the hosted version strings (`…002920`, `…002942`) differ from the repository filename timestamps (`…002922`, `…002943`). That remains **unknown**.
- The empty `name` fields do not establish a UUID-based link to the repository filenames.
- `created_by` identifies the recorded creator value. It does not identify the exact source file or the mechanism by which each version was assigned.
- A rename or copy within the repository is contradicted by Git history. Whether the version was assigned before the file was named, and whether the rows were written by platform tooling or otherwise, remain unproven.
- **Scope.** This establishes what the two history rows recorded. It does not establish that the current hosted objects still reflect that SQL; the catalog shows later changes (for example, the helper functions now match Drizzle `0000`). It does not reconcile the Supabase and Drizzle migration histories.

#### 3.1.2 Drizzle migration-history hash comparison (`0000`–`0011`)

**Repository evidence for `0000` (R).**

| Property | Value |
|---|---|
| File | `drizzle/migrations/0000_f12_restore_self_scoped_authorization_helpers.sql` |
| Byte length | 1,111 |
| SHA-256 | `14b522dffed0cc52b44e1ecba352b75d1e5378aa3b75809703251f111ba87881` |
| MD5 | `b5cdf98b5415627732d940e4d83c81c8` |
| Characteristics | ASCII only; no byte-order mark; no carriage returns; no trailing newline; no `--> statement-breakpoint` markers |
| History | Single commit `8dadb0d` (2026-11-18, `gpt-engineer-app[bot]`); unchanged in the working tree |
| Journal | `idx` 0, `when` `1794977880135` |

`drizzle.config.ts` sets no custom migrations table or schema. The Drizzle migrator package is not installed in the working tree, so the tracking behaviour cannot be verified from repository code.

**Hosted query (H).** The owner ran the following query manually in Lovable SQL Editor:

```sql
BEGIN; SET TRANSACTION READ ONLY;
SELECT to_jsonb(m) AS row_data,
       EXISTS (SELECT 1 FROM jsonb_each_text(to_jsonb(m)) e
               WHERE e.value = '14b522dffed0cc52b44e1ecba352b75d1e5378aa3b75809703251f111ba87881') AS has_repo_0000_sha256,
       EXISTS (SELECT 1 FROM jsonb_each_text(to_jsonb(m)) e
               WHERE e.value = '1794977880135') AS has_journal_idx0_when
FROM drizzle.__drizzle_migrations m;
ROLLBACK;
```

The query returns each row whole through `to_jsonb`, so it assumes no column names beyond the table confirmed by Q0.

**Result (H).** Twelve rows were returned, IDs 1–12, each with exactly the columns `id`, `hash` and `created_at`. No column holds SQL text. Row `id = 1` returned `has_repo_0000_sha256 = true` and `has_journal_idx0_when = true`. Rows 2–12 returned false for both flags, as expected, because each records a different migration.

**Twelve-row comparison (H, R).** The owner-supplied `id`, `created_at` and `hash` of every row were compared individually with `drizzle/migrations/meta/_journal.json` and with the raw-file SHA-256 of each of the twelve files under `drizzle/migrations/`:

| Hosted `id` | Hosted `created_at` | Journal `idx` | Journal tag | Journal `when` | Hosted `hash` | Repository SHA-256 | Hash match | Timestamp match |
|---|---|---|---|---|---|---|---|---|
| 1 | `1794977880135` | 0 | `0000_f12_restore_self_scoped_authorization_helpers` | `1794977880135` | `14b522dffed0cc52b44e1ecba352b75d1e5378aa3b75809703251f111ba87881` | `14b522dffed0cc52b44e1ecba352b75d1e5378aa3b75809703251f111ba87881` | yes | yes |
| 2 | `1794982082066` | 1 | `0001_f11_requester_status_notifications` | `1794982082066` | `596da9d656a1ce418c81751ba998b65390fd837dc01126c407954cee43ac779c` | `596da9d656a1ce418c81751ba998b65390fd837dc01126c407954cee43ac779c` | yes | yes |
| 3 | `1794982444411` | 2 | `0002_f11_restrict_notification_grants` | `1794982444411` | `cfb1c5f39a1dd0352dc002651ba03f31c6ba32647755ac0e6f3e2d798324b3e9` | `cfb1c5f39a1dd0352dc002651ba03f31c6ba32647755ac0e6f3e2d798324b3e9` | yes | yes |
| 4 | `1796417636464` | 3 | `0003_f5_f6_logging_and_linking` | `1796417636464` | `c5504bc26548294744f7b10e03264898b2faddd4135381ae77ff2a525940b3a2` | `c5504bc26548294744f7b10e03264898b2faddd4135381ae77ff2a525940b3a2` | yes | yes |
| 5 | `1796417643000` | 4 | `0004_f6_revoke_anonymous_links` | `1796417643000` | `8927f84afb8f1f8f5b20f376c681b274dbc3f8b52ba51c64b4ca7b7713204cf4` | `8927f84afb8f1f8f5b20f376c681b274dbc3f8b52ba51c64b4ca7b7713204cf4` | yes | yes |
| 6 | `1796417655620` | 5 | `0005_f6_activity_privacy_exact_dismissal_and_symmetric_audit` | `1796417655620` | `aa0424b91ca4f5e1c0600440fdddaf93e13839727713340e979de5ca86abfd3b` | `aa0424b91ca4f5e1c0600440fdddaf93e13839727713340e979de5ca86abfd3b` | yes | yes |
| 7 | `1796417689383` | 6 | `0006_f5_durable_audit_evidence_and_protected_retry` | `1796417689383` | `174dedfd504b24dc249b8f8b97786b01b0f1352683c6906417e20e9aaf609150` | `174dedfd504b24dc249b8f8b97786b01b0f1352683c6906417e20e9aaf609150` | yes | yes |
| 8 | `1796417710441` | 7 | `0007_f6_durable_post_commit_link_jobs` | `1796417710441` | `b1f9a341b3c2c7c0f10885cbd863d276aaf63f451e58bae851ba35e95292ca71` | `b1f9a341b3c2c7c0f10885cbd863d276aaf63f451e58bae851ba35e95292ca71` | yes | yes |
| 9 | `1796417717881` | 8 | `0008_f5_fail_closed_durable_capture_errors` | `1796417717881` | `8c9ac28998d41c894384985b804e86a029d2fb0087e57fbb5adf9f54383f7bb5` | `8c9ac28998d41c894384985b804e86a029d2fb0087e57fbb5adf9f54383f7bb5` | yes | yes |
| 10 | `1796423836406` | 9 | `0009_f10_reviewer_notifications` | `1796423836406` | `0d1a0af9b46b7ed1d5f91a62ee3237ee71bca629dcfbd929718b1aec059c9462` | `0d1a0af9b46b7ed1d5f91a62ee3237ee71bca629dcfbd929718b1aec059c9462` | yes | yes |
| 11 | `1796428634646` | 10 | `0010_admin_request_status_management` | `1796428634646` | `7da5fa077ad5c41508c378f798a58c678d308d7e7109131a45f6c9700c7b7c5a` | `7da5fa077ad5c41508c378f798a58c678d308d7e7109131a45f6c9700c7b7c5a` | yes | yes |
| 12 | `1796430998199` | 11 | `0011_admin_self_review_start_review` | `1796430998199` | `c2f82bd3948dc7ec4dc8988202727d99e2efdacc9c59d04eb9f439e4ae6c3608` | `c2f82bd3948dc7ec4dc8988202727d99e2efdacc9c59d04eb9f439e4ae6c3608` | yes | yes |

Completeness checks (R):
- The repository holds exactly twelve `.sql` files, and they are the twelve journal tags.
- Journal `idx` values run 0–11 with no gap. Hosted IDs run 1–12 with no gap.
- All twelve hosted hashes are distinct, and each repository hash appears in exactly one hosted row.
- All twelve files are ASCII only with no carriage returns, so encoding or line endings cannot account for a difference.
- No mismatch, missing value or ambiguity was found.

**Conclusion.**

- **Match.** Each hosted row `id = n` records a `hash` equal to the raw-file SHA-256 of repository migration `idx = n − 1` and a `created_at` equal to that migration's journal `when`. This holds individually for all twelve migrations `0000`–`0011`.
- **Interpretation.** (I) Under the standard Drizzle convention, the migrator records the SHA-256 of the migration file's SQL text as `hash` and the journal `when` as `created_at`. That convention is from knowledge of drizzle-orm and is not verified from the project's own runner implementation. Under it, the evidence establishes matching recorded hashes. That strongly establishes that the hosted migration history records the repository migrations `0000`–`0011` as applied, in journal order.
- **Qualification.** The tracking table stores hashes, not the complete SQL text. The complete hosted SQL of no Drizzle migration was retrieved or compared. Equality rests on a SHA-256 match, a strong practical check rather than a mathematical proof against hash collisions. The rows show what the history recorded as applied. They do not establish that the current hosted objects all reflect those files: later DDL outside the tracked history, or objects not yet compared by definition, would not be visible in these rows. Object-level evidence remains as recorded in sections 3.2–3.9, where several function versions are still not established (section 3.3).
- **Independent support for the expected `0000` effects.** The hosted body hashes of `has_role` and `is_admin_or_reviewer` match the `0000` definitions (section 3.3). Q9 shows EXECUTE on both helpers held by `authenticated` and `service_role` and not by PUBLIC or `anon`, consistent with `0000:30-33`. The `service_role` grant comes from neither migration history (I: platform default privileges). These are current-state catalog observations, consistent with the `0000` effects; on their own they would not establish full-file equality.
- **Scope.** This closes the hosted Drizzle migration-history hash-comparison gap for `0000`–`0011`. It does not reconcile the Supabase and Drizzle migration histories, does not verify the current definition of every migration-defined object, and does not approve any section 4 disposition.

### 3.2 Q1: tables

- (H) 11 tables present (the Q1 query restricted results to `relkind IN ('r','p')`), all owned by `postgres`, RLS enabled and FORCE RLS disabled: `financial_requests`, `profiles`, `request_attachments`, `user_roles`, `workflow_events`, `f5_audit_records`, `f6_link_jobs`, `request_links`, `reviewer_notification_events`, `reviewer_notifications`, `requester_status_notifications`.
- (H) Absent under expected `public` names: `approval_stage_tracking`, `workflow_initialization_state`, `request_workflow_amendments`, `approval_stage_reviewer_assignments`, `reviewer_queue_assignments`, `f24_email_outbox`, `f24_notification_events`, `f24_notifications`.
- (R) Every present table is explained by the baseline or by Drizzle `0001`, `0003`, `0006`, `0007` or `0009`.

### 3.3 Q2: functions and hashes

| Function | Hosted (H) | Repository definition with that hash (R) | Attribution |
|---|---|---|---|
| `has_role` | body MD5 `4e187b9f5513869bceeb42f61ceeb196`, DEFINER | Drizzle `0000:1` (baseline `21f29efa7ed57d7571e2b2e8d07e7915`; F21 `d16aca7d3645978499fe92cc0e76b82f`) | **Drizzle 0000** (body hash) |
| `is_admin_or_reviewer` | body MD5 `bae9bcf4272d42b18d409ff666ccb3b8`, DEFINER | Drizzle `0000:15` (baseline `f97b72d08741c49bd414858af6a85322`; F21 `b9303142073b6d7b538882ab8afba101`) | **Drizzle 0000** (body hash) |
| `guard_financial_request_status` | body MD5 `ba875c9cdf501faa2d344368b9320535`, INVOKER, `pg_catalog, public, pg_temp` | Drizzle `0011:1-3` | **Drizzle 0011** (body hash) |
| Seven F5/F6 functions (below) | `pg_get_functiondef()` MD5 values supplied by the owner | Latest Drizzle (`0006`, `0007`, `0008`) | **Exact match** where hashes were supplied |
| `f5_log_financial_request`, `f5_log_request_attachment`, `f6_link_profile_to_requests`, `f6_link_requester_profile`, `f5_tracked_fields`, `update_updated_at_column` | present; hashes not supplied | Several candidate versions (section 3.3.1); two have identical bodies on both paths | **Not established** |
| F10/F11 functions | present; F10 access/retry `search_path=pg_catalog, pg_temp` | Defined only in Drizzle `0001`/`0009`; search_path consistent with `0009:2,139` | **Exact version not established** (not hash-verified) |

Owner-supplied `pg_get_functiondef()` MD5 values (H), each reproduced exactly offline from the latest Drizzle definition (R; reconstruction format `SET search_path TO 'public', 'pg_temp'`, `$function$` delimiters, trailing newline, identical for all seven):

| Function | Hosted MD5 | Matching Drizzle definition |
|---|---|---|
| `f6_add_link(uuid,uuid,text,text)` | `d6c34d3e158cc5e2bae79245c958467c` | `0006:131-145` |
| `f6_link_related_requests()` | `c0a9150032a175d7e456af68ae9f1e41` | `0007:38-53` |
| `f5_deliver_audit_record(uuid)` | `1daa2aa02de84684b8359632722a45f4` | `0006:31-50` |
| `f5_record_audit(uuid,uuid,text,text,jsonb)` | `340f6b935540bd25b1430ad8682c21f8` | `0008:1-13` |
| `f5_retry_audit_records(integer)` | `a39be80bef94b24b9b1e8c6d200c3d27` | `0006:62-80` |
| `f6_process_request_links(uuid)` | `2cfe6a62be119317434971282c18d39b` | `0007:18-36` |
| `f6_retry_link_jobs(integer)` | `a77b5a9b3570db6e9d76f0d0d15bc3f6` | `0007:55-79` |

(H) Absent under expected `public` names:

- F16: `f16_can_view_approval_stage`, `f16_is_admin`, `f16_is_admin_or_reviewer`, `f16_record_approval_decision`, `f16_start_initial_approval_stage`.
- W5: `f19_claim_workflow_initialization`, `f19_complete_workflow_initialization`, `f19_is_valid_queue_id`, `f19_request_has_initialized_workflow`.
- W6: `f19_amend_request_workflow`.
- F19 guards: `f19_assign_request_created_at`, `f19_guard_request_created_at`, `f19_guard_request_status`, `f19_guard_request_workflow_fields`, `f19_guard_stage_history`, `f19_guard_workflow_event_provenance`.
- F24: `f24_dispatch_email_notifications`, `f24_process_deadline_notifications`, `f24_set_reviewer_queue_assignment`, `f24_snapshot_stage_reviewers`, `f24_sync_stage_reviewer_assignments`.
- F4/F22: `f22_normalize_financial_request`, `f4_enforce_request_metadata`, `f4_sync_attachment_metadata`.

#### 3.3.1 Repository body hashes for outstanding comparisons (R)

`md5(prosrc)` of each repository definition, for comparison with a future hosted `md5(prosrc)` result. Bold rows are the latest Drizzle definitions.

| Function | Definition | md5 | len |
|---|---|---|---|
| `f5_log_financial_request` | S `20261015130000:40` / S F13 `20261115190000:27` / D `0003:19` / D `0006:87` / **D `0011:35`** | `91c79c1e…` / `b7e041b4…` / `7bd9d36a…` / `d17f3f04…` / **`15aee28fa16db04f23a4845dd97c0802`** | 2525 / 3197 / 2442 / 1861 / **2065** |
| `f5_log_request_attachment` | S `20261015130000:123` / D `0003:100` / **D `0006:119`** | `5c263a86…` / `70e2668f…` / **`30dbcc734bba4723243582e51b82214a`** | 990 / 872 / **678** |
| `f5_tracked_fields` | S `20261015130000:28` = D `0003:7` / S F13 `20261115190000:5` | `4d38be34a45dfeb95c07b7cce0356851` / `91923d4fdbf4bc4a519c1dd0783f85ba` | 207 / 276 |
| `f6_link_profile_to_requests` | S `20261015140000:90` / D `0003:178` | `062cd32fecefc566b6d289f7714c4347` / `090e3577c5145246e614d2870db72ff4` | 499 / 366 |
| `f6_link_requester_profile` | S `20261015140000:48` = D `0003:158` | `07fc8b2ad6924c8c829b1b19696eb293` | 197 |
| `update_updated_at_column` | S `20260428002922:75` | `301a884953d37769916294bb60562e05` | 52 |

Identical bodies on both paths (`f5_tracked_fields` first version, `f6_link_requester_profile`) cannot be attributed to one history by hash.

### 3.4 Q3: triggers

- (H) Ten non-internal triggers, all `tgenabled = 'O'`:
  - `profiles`: `f6_link_profile_to_requests` (AFTER INSERT); `update_profiles_updated_at` (BEFORE UPDATE).
  - `financial_requests`: `f10_notify_reviewers` (AFTER INSERT OR UPDATE OF status); `f11_notify_requester_status` (AFTER INSERT OR UPDATE OF status); `f5_log_financial_request` (AFTER INSERT OR UPDATE); `f6_link_related_requests` (AFTER INSERT OR UPDATE OF grant_number, university_program, amount, department, funding_source); `f6_link_requester_profile` (BEFORE INSERT); `guard_financial_request_status` (BEFORE UPDATE OF status); `update_financial_requests_updated_at` (BEFORE UPDATE).
  - `request_attachments`: `f5_log_request_attachment` (AFTER INSERT OR DELETE).
- (R) Each name and binding corresponds to the baseline (`update_*_updated_at`) or Drizzle (`0001:43`, `0003:96,144,174,202,328`, `0009:152`, `0010:51`).
- (H) Not present in the results: `zz_f19_guard_request_status`, `f19_guard_request_workflow_fields`, the `f19_*created_at` triggers, `f19_guard_workflow_event_provenance`, `f22_*`, `f4_*`.
- **The Drizzle status guard is present, attached and enabled. The expected Supabase F19 status guard was not present.**
- **The legacy F6 inline trigger is attached and enabled.** Function presence and hashes alone do not establish trigger attachment; Q3 does.

### 3.5 Q4 and Q5: policies

The owner ran the detailed policy queries Q4a (all `public` policies), Q4b (presence of repository-defined policy names), Q4c (functions that `public` policies depend on), Q5a (all `storage.objects` policies), Q5b (presence of baseline and F20 storage policy names), Q5c (`storage.objects` RLS settings), Q5d (the `request-attachments` bucket) and Q5e (functions that storage policies depend on). These are **catalog configuration** results. They do not establish effective access for a given user, and they do not establish runtime reachability through PostgREST, the Storage API or client code.

Hosted expressions are re-rendered by PostgreSQL, so they were compared with repository definitions by meaning, not by hash. Policy names alone were not used for attribution.

**Q4: `public` policies (H, compared with R).** All 25 Q4a policies appear in the Q4b present set; Q4a returned no `public` policy that the repository does not define. No policy targets `anon`; every policy targets `authenticated`.

| Table | Hosted policies (H) | Hosted expression corresponds to (R) | Repository definitions not present on hosted |
|---|---|---|---|
| `user_roles` | `Admins can manage role records` (ALL; USING and CHECK `has_role(auth.uid(),'admin')`); `Users can view their own role records` (SELECT; own row or `has_role(...,'admin')`) | Baseline `20260428002922…:130-137` | F16 `20261114011621…:71-120`, which drops `Admins can manage role records` and creates `Admins can insert/update/delete role records` and an `f16_is_admin()` SELECT variant |
| `profiles` | SELECT (own row or `is_admin_or_reviewer(auth.uid())`); INSERT and UPDATE (own row) | Baseline `:117-128` | F16 `20261114011621…:53-63` (`f16_is_admin_or_reviewer()` SELECT variant) |
| `financial_requests` | SELECT (own or `is_admin_or_reviewer(auth.uid())`); INSERT (`auth.uid() = user_id`); UPDATE (own while `status = 'submitted'`, or `is_admin_or_reviewer(auth.uid())`) | Baseline `:139-150` | F16 `20261114012543…:17-45` (`f16_is_admin_or_reviewer()` variants) |
| `request_attachments` | SELECT (own or `is_admin_or_reviewer(auth.uid())`); INSERT (`auth.uid() = user_id` only); DELETE (own or `has_role(auth.uid(),'admin')`) | Baseline `:152-163` | F16 `20261114012543…:59-84` variants; all three F20 replacements (`20261202120000…:59-110`) |
| `workflow_events` (permissive) | SELECT via parent-request visibility; INSERT `actor_user_id = auth.uid()` on own request; INSERT `is_admin_or_reviewer(auth.uid())` | Baseline `:164-187` | F16 variants (`20261114012543…:91-127`); F13 `Authorized users can view permitted audit history` (`20261115200000…:13`, `20261115210000…:13`) and F13's removal of the client INSERT policies. The F13 "drop only" names `Users can update workflow events` and `Users can delete workflow events` are absent |
| `workflow_events` (restrictive) | `F6 linked activity requires both permitted requests` (SELECT); `F6 linked activity is generated by the database` (INSERT CHECK `event_type <> 'record_linked'`) | Drizzle `0005:12-24` | — |
| `request_links` | `Reviewers can dismiss links` (DELETE; `has_role` reviewer or admin, and both requests exist); `Users can view links between permitted requests` (SELECT; both requests visible) | Dismiss: Drizzle `0005:4-10` (the `0003` and Supabase `20261015140000` versions use `is_admin_or_reviewer`). View: Drizzle `0003:228-240` and Supabase `20261015140000:143-155` define the same text, so it cannot be attributed to one history | — |
| `f5_audit_records` | SELECT: parent visible, and for `record_linked` the linked request visible | Drizzle `0006:18-24` | — |
| `f6_link_jobs` | SELECT: parent request visible | Drizzle `0007:14-15` | — |
| `reviewer_notification_events`, `reviewer_notifications` | F10 policies through `f10_reviewer_access()`, recipient or `has_role(...,'admin')`, and parent existence | Drizzle `0009:25-60` | — |
| `requester_status_notifications` | F11 SELECT and UPDATE: `recipient_user_id = auth.uid()` | Drizzle `0001:15-18` | — |

**Q4c: dependencies (H).** `public` policies depend only on `auth.uid()` (owner `supabase_auth_admin`, INVOKER), `has_role(uuid, app_role)`, `is_admin_or_reviewer(uuid)` and `f10_reviewer_access()` (all owned by `postgres`, SECURITY DEFINER). No policy depends on an `f16_*` function, which is consistent with section 3.3. The F5, F6 and restrictive `workflow_events` policies call no functions. (PG) Their `EXISTS (… financial_requests …)` subqueries are evaluated under the `financial_requests` policies for the calling role.

**Q5: storage (H, compared with R).**

- `storage.objects` has exactly the four baseline policies: `Users can view permitted request files` (SELECT), `Users can upload own request files` (INSERT), `Users can update own request files` (UPDATE) and `Users can delete own request files` (DELETE). Their expressions correspond to baseline `20260428002922…:193-222`: bucket `request-attachments`, first path segment equal to `auth.uid()`, with `is_admin_or_reviewer(auth.uid())` on read and `has_role(auth.uid(),'admin')` on delete.
- The three F20 replacement policies (`20261202120000…:162-210`) are **absent**: `Users can upload attachment files to their own requests`, `Users can read attachment files on requests they can view`, `Uploaders can delete attachment files on requests they can view`. The baseline UPDATE policy, which F20 drops without replacement, is present.
- Q5c: `storage.objects` has RLS enabled and FORCE RLS disabled, owner `supabase_storage_admin`.
- Q5d: the `request-attachments` bucket exists and is private (`public = false`), with no configured file-size limit and no MIME-type restriction (both null). This matches baseline `:189-191`.
- Q5e: storage policies depend on `auth.uid()`, `storage.foldername(text)` (owner `supabase_storage_admin`, INVOKER), `has_role` and `is_admin_or_reviewer`.

**Hosted F20 attachment authorization.** At the catalog level the F20 attachment remediation is **not applied**. The hosted `request_attachments` and `storage.objects` policies are the baseline definitions it replaces. This is consistent with the remediation's recorded status, "implemented but not deployed" (`docs/F20_Security_Finding_Cross_User_Attachment_Insert.md`). Whether the documented defect is exploitable on hosted is **not** established; that would require separately authorized runtime verification.

**F20 predecessor-state difference (R and H).** The F20 implementation plan describes a predecessor state in which the F16 policy fixes are applied (`docs/F20_Attachment_Authorization_Implementation_Plan.md:40-41` cites `20261114012543`), and its implementation basis contained the F19 and F13 migrations (plan line 4). On hosted, the F16, F19 and F13 objects and policies are absent, and `financial_requests` visibility uses `is_admin_or_reviewer(auth.uid())` from Drizzle `0000`. The F20 policies inherit visibility from the `financial_requests` SELECT policy, so their effective meaning on hosted may differ from what was verified locally. The F20 local and disposable verification must be repeated against a hosted-equivalent predecessor before a Drizzle port is authorized.

**F20 approval scope (A).** AA-1 to AA-8 were approved on 2026-12-02, subject to the qualifications recorded in each item, and Approach A is authorized for local and disposable verification only (`docs/F20_Attachment_Authorization_Decision_Record.md:4`; plan status line). That approval does not authorize a Drizzle-path port or a hosted deployment; each requires separate owner authorization. U-1, U-2, U-3 (administrative deletion, parts a–d), U-4, U-5, U-6, U-8 and U-10 remain open. The approved remediation removes the administrator branch for deleting other users' attachments during remediation (plan section 4.4, G1); the hosted baseline DELETE policies still contain that branch. The decision record lists U-6 (authorization for hosted inspection) as "Not authorized"; reconciling that status with the owner's own read-only inspection is for the owner.

**`workflow_events` INSERT (catalog configuration, H and PG).**

- For `authenticated`, an inserted row must satisfy at least one permissive INSERT policy and every restrictive INSERT policy.
- Direct `authenticated` insertion of `record_linked` is blocked by `F6 linked activity is generated by the database`.
- (I) The permissive policies otherwise admit other event types: for a requester, on their own request with `actor_user_id = auth.uid()`; for any user for whom `is_admin_or_reviewer(auth.uid())` holds, on any request, with no constraint on `actor_user_id`, `event_type`, `metadata` or `created_at`. In Drizzle `0000:15-25` that helper includes admin, reviewer and leadership. This is an inference from the catalog, not a runtime test.
- `service_role` and `postgres` have BYPASSRLS (earlier owner-supplied observation), so neither these permissive nor these restrictive policies apply to them or to `postgres`-owned SECURITY DEFINER functions such as `f5_deliver_audit_record`. Control of those paths lies in EXECUTE grants and in the functions' own checks.
- (PG) No UPDATE or DELETE policy exists on `workflow_events`, no DELETE policy on `financial_requests` or `profiles`, and no UPDATE policy on `request_attachments`, so RLS default-deny blocks those row operations for `authenticated` despite the Q6 grants. TRUNCATE is outside RLS (section 3.6).

### 3.6 Q6 and Q7: grants

(H) Q6 lists seven table privileges: DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.

| Table | Role | Privileges |
|---|---|---|
| `financial_requests` | `anon` | all seven |
| `financial_requests` | `authenticated` | all seven |
| `workflow_events` | `authenticated` | all seven |
| `workflow_events` | `service_role` | all seven |
| `request_attachments` | `authenticated` | all seven |
| `f5_audit_records` | `authenticated` | SELECT |
| `f5_audit_records` | `service_role` | all seven |
| `f6_link_jobs` | `authenticated` | SELECT |
| `f6_link_jobs` | `service_role` | all seven |
| `request_links` | `authenticated` | SELECT, DELETE |
| `request_links` | `service_role` | all seven |
| `storage.objects` | `authenticated` | SELECT, INSERT, UPDATE, DELETE |
| `storage.objects` | `service_role` | SELECT, INSERT, UPDATE, DELETE, REFERENCES, TRIGGER, TRUNCATE |

`request_event_chains` was absent.

- (R) F5/F6 grants match `0005:1-3`, `0006:14-16`, `0007:10-12`. No Drizzle migration grants on the baseline tables. The Supabase F13/F19 revokes (`20261115200000…:44-48`, `20261119120100…:142-143`) are not reflected. (I) The broad grants appear to be platform defaults.
- **TRUNCATE is a confirmed table-level grant** for each role and table pair in Q6 that shows "all seven" or lists it explicitly: `anon` and `authenticated` on `financial_requests`; `authenticated` and `service_role` on `workflow_events`; `authenticated` on `request_attachments`; `service_role` on `f5_audit_records`, `f6_link_jobs`, `request_links` and `storage.objects`.
- (Doc-PG) Row-level security does not govern TRUNCATE ("operations that apply to the whole table, such as TRUNCATE… are not subject to row security").
- (I) Holding the privilege is distinct from its reachability. PostgREST exposes no TRUNCATE operation, so an ordinary API caller is not shown to be able to invoke it. Exercising it requires a connection path that can issue arbitrary SQL as that role. Whether any such path exists is not established.
- (U) PostgreSQL 17 includes a separate MAINTAIN privilege. The seven-privilege Q6 output does not establish whether MAINTAIN is granted. Further privilege enumeration is a separate question from the confirmed TRUNCATE finding.
- (H) Q7: broad column-level ACLs on `financial_requests`, `request_attachments` and `workflow_events`, including `anon`; `request_links` shows `authenticated` SELECT on its listed columns; no `request_event_chains` column grants.
- Broad grants do not by themselves establish effective row access where RLS applies; that depends on the policies.

### 3.7 Q8: D340/F20 object search

(H) No rows for the event-chain, operation-context, audit-staging, F20-prefixed, trusted-context and event append/writer patterns. (I) Absence is established under the inspected names and patterns only, not under every possible name or schema.

### 3.8 Q9: EXECUTE grants

(H) All returned functions are owned by `postgres`.

| Grantees | Functions |
|---|---|
| `authenticated` only | `f10_retry_reviewer_event(_event_id uuid)` (DEFINER, `pg_catalog, pg_temp`); `f10_reviewer_access()` (DEFINER, `pg_catalog, pg_temp`) |
| `service_role` only | `f11_notify_requester_status()`, `f5_deliver_audit_record(_id uuid)`, `f5_log_financial_request()`, `f5_log_request_attachment()`, `f5_record_audit(…)`, `f6_add_link(…)`, `f6_link_profile_to_requests()`, `f6_link_related_requests()`, `f6_link_requester_profile()`, `f6_process_request_links(_request uuid)` |
| `authenticated` and `service_role` | `f5_retry_audit_records(_limit integer)`, `f6_retry_link_jobs(_limit integer)`, `has_role(…)`, `is_admin_or_reviewer(…)` |
| PUBLIC, `anon`, `authenticated`, `service_role` | `f5_tracked_fields()` (INVOKER), `update_updated_at_column()` (INVOKER) |

- (R) Consistent with the Drizzle revokes and grants (for example `0000:30-33`; `0007:81-84`; `0006` for F5; `0009`, where F10 delivery is revoked even from `service_role`).
- (I) `f10_deliver_reviewer_event`, `f10_notify_reviewers` and `guard_financial_request_status` carry no API-role grants, consistent with `0009` and `0010:49`.
- (I) EXECUTE grants do not prove a caller can perform an operation. `authenticated` EXECUTE on both retry functions is subject to their internal AAL2-administrator gate (`0006:66-68`, `0007:59-61`).

### 3.9 Q10: full public inventory

(H) **32 records: 11 relations and 21 functions**, all owned by `postgres`.

- **Relations.** The Q10 relation query included `relkind IN ('r','p','v','m')` and did not return `relkind`, so the 11 records are relations, not necessarily ordinary tables: `f5_audit_records`, `f6_link_jobs`, `financial_requests`, `profiles`, `request_attachments`, `request_links`, `requester_status_notifications`, `reviewer_notification_events`, `reviewer_notifications`, `user_roles`, `workflow_events`.
- **Functions:** `f10_deliver_reviewer_event`, `f10_notify_reviewers`, `f10_retry_reviewer_event`, `f10_reviewer_access`, `f11_notify_requester_status`, `f5_deliver_audit_record`, `f5_log_financial_request`, `f5_log_request_attachment`, `f5_record_audit`, `f5_retry_audit_records`, `f5_tracked_fields`, `f6_add_link`, `f6_link_profile_to_requests`, `f6_link_related_requests`, `f6_link_requester_profile`, `f6_process_request_links`, `f6_retry_link_jobs`, `guard_financial_request_status`, `has_role`, `is_admin_or_reviewer`, `update_updated_at_column`.
- (I) Cross-check: the 18 Q9 functions plus the three without API grants equal 21.

### 3.10 Related owner-supplied observations outside Q0–Q10

Earlier owner-supplied read-only results (H, December 2026), used in sections 5 and 6:

- `postgres` has BYPASSRLS and CREATEROLE and is not a superuser; `service_role` has BYPASSRLS.
- An active pg_cron job `f56-recovery` runs every five minutes as `postgres` through `pg_net` to the F56 HTTP route; its command does not directly call the F6 queue function.
- The hosted `f6_link_jobs` has the seven legacy columns. Request-link, F5 staging and `record_linked` event aggregates were also supplied.

## 4. Migration-history reconciliation matrix

**Apart from the two owner-confirmed baseline decisions recorded in section 6.1, all dispositions in this table are proposals for owner review only. None is approved.**

| Object / feature | Path / evidence (R) | Hosted (H) | Material difference | Proposed category |
|---|---|---|---|---|
| Baseline tables, `update_updated_at_column`, baseline and storage policies | S `20260428002922…`, `…002943` | Tables present; baseline policy expressions live on `profiles`, `user_roles`, `financial_requests`, `request_attachments`, permissive `workflow_events` and `storage.objects`; private bucket present; tracking versions differ from filenames; recorded SQL content matches the files by byte length and MD5 (version assignment unknown) | Drizzle depends on, but does not create, the baseline | **Owner-confirmed (section 6.1):** `…002922` retained unchanged as the canonical historical definition of the foundational schema, with hosted objects not recreated or replayed; `…002943` retained unchanged in Git as historical evidence and excluded from the fresh-environment execution baseline. **Proposed, not approved:** the explicit Drizzle-path baseline record and the remaining baseline reconciliation |
| F16 policy fixes | S `20261114011621`, `20261114012543` | Not applied: baseline expressions live; F16 split `user_roles` policies absent; no policy depends on an `f16_*` helper | F16 helper intent overlaps Drizzle `0000` | **Retire or redesign** |
| `has_role` / `is_admin_or_reviewer` | S baseline; S F21 `20261119120000…:13-60`; D `0000` | D `0000` bodies; Drizzle history row 1 records the repository `0000` file by SHA-256 (section 3.1.2) | Equivalent self-scoped intent; different text and grants | **Retain D**; **retire S F21** |
| F16 approval stages | S `20261113160000`–`20261203200000` | Absent under inspected names | Called by application code | **Port or redesign** |
| W5 claim | S `20261119030549…:290-527` | Absent under inspected names | Called by application code; lease pattern | **Port or redesign** |
| W6 amendment | S `…030549:760`, `20261119072711…:49` | Absent under inspected names | Needed for OD-2 (b); U9 open | **Redesign** |
| F19 status guard | S `…072711:527` | Absent; Drizzle guard active | Owner-equals-trust vs role/session-based; conflicting status rules | **Retire / leave unapplied**, or redesign |
| F19 workflow-field and created-at guards | S `…030549:265`; `20261119120100…:105,111` | Absent under inspected names | Integrity rules not present on the Drizzle path | **Redesign** |
| F19 provenance guard | S `20261119130000…:25-98` | Absent under inspected names | Owner-equals-trust; PV-5/6/7 open | **Redesign** (D340 writer model) |
| F13 audit recording and permissions | S `20261115190000…`, `…200000…`, `…210000…` | Grants not reflected; baseline permissive `workflow_events` policies live; F13 audit-history policy absent; F5 functions from Drizzle where hashes were supplied | F13 removes direct `authenticated` writes; Drizzle relies on a restrictive `record_linked` check | **Redesign** (D309, D340) |
| F5 durable audit | D `0006`, `0008` | Present; exact where hashes were supplied | Deferred, trapped delivery conflicts with OD-2 Q1 for protected events | **Redesign** under OD-2; recovery continuity is a separate decision |
| F6 linking and queue | D `0003`–`0007`; S `20261015140000` | Drizzle versions exact where hashes were supplied; trigger active | No U11, no operation identity, error traps, backdating | **Redesign or retire** the legacy path |
| F6 profile helpers | D `0003:158-204`; S `:48,90` | Present; version not established (Drizzle history records `0003` by SHA-256, section 3.1.2, but the function bodies are not hash-compared) | One body identical on both paths, one differs | **Retain**, pending hash check |
| Drizzle status guard | D `0010`, `0011` | Present, attached, enabled; body matches `0011` | AGENTS.md project rule | **Retain** as the existing project rule; trust-anchor review open |
| F10 / F11 | D `0001`, `0002`, `0009` | Present; exact version not established (Drizzle history records `0001`, `0002` and `0009` by SHA-256, section 3.1.2, but the function bodies are not hash-compared) | — | **Retain**, pending hash check |
| F22 / F4 | S `20261015120000`, `20261016120000` | Absent under inspected names | Normalization and metadata rules not enforced in the database | **Port, redesign or leave unapplied** |
| F20 attachment authorization | S `20261202120000` | **Not applied** at catalog level: all three `request_attachments` and all three `storage.objects` replacement policies absent; baseline policies live (section 3.5) | Attachment and storage RLS; the plan's assumed predecessor state (F16 applied) differs from hosted | **Port**: re-express approved Approach A on the Drizzle path. Existing approval covers local and disposable verification only; re-verification against a hosted-equivalent predecessor, a Drizzle port and any hosted deployment each require separate authorization; U-1, U-2, U-3 (a–d), U-4, U-5, U-6, U-8, U-10 open |
| F24 | S `20261203190000`–`20261203220000` | Absent under inspected names | **Out of scope** unless separately approved | **Leave unapplied** |
| D340 context, writer, chains | Neither path | Absent under inspected patterns (Q8) | Required by approved architecture | **Design new** |
| Trusted creation, amendment and edit entry points | Neither path | None in Q9 | OD-2 items (a)–(d) | **Design new** |

## 5. Conflicts and deployment risks

- **Baseline and ordering.** Drizzle assumes a baseline it never creates, and the tracked baseline versions do not equal the repository filenames; the recorded SQL content matches the files by byte length and MD5, but how the versions were assigned is unknown (section 3.1.1). (I) Applying `supabase/migrations` after Drizzle would overwrite `has_role`, the F6 functions and `f5_log_financial_request` via `CREATE OR REPLACE`, and would add a second status guard.
- **Helpers.** Three versions of each helper exist; hosted runs Drizzle `0000` by body hash, and hosted Drizzle history row 1 records the repository `0000` file by SHA-256 (section 3.1.2). F21 would re-grant differently.
- **Status guard and trust anchor.** The hosted Drizzle guard exempts `service_role` and `session_user IN ('postgres','supabase_admin')` (`0011:8`). F19 trusts table-owner execution. Porting the F19 guards or provenance unchanged would conflict.
- **`workflow_events`.** `authenticated` holds all seven listed privileges. The baseline permissive INSERT policies (`20260428002922…:174-187`) are live alongside the restrictive `record_linked` check (section 3.5). (I) At the catalog level, direct `authenticated` inserts of other event types are admitted for requesters on their own requests and, without actor or event-type constraint, for users for whom `is_admin_or_reviewer` holds; this is not runtime-tested. No hosted provenance guard distinguishes client from database events. This bears on D309 and PV-5/6/7.
- **`request_links`.** Grants match Drizzle `0005`. Direct DELETE by reviewers and admins under `0005:4-10` can create half-pairs.
- **F5/F6 durable path.** Delivery is trapped and deferred, and events are backdated via `created_at = occurred_at` (`0006:39-41`). F56 runs every five minutes through `service_role`. F5 retry is bundled with F6 retry in one route and schedule (`src/routes/api/public/f56-recovery.ts:22-23`).
- **Legacy F6 inline trigger.** It is attached and enabled, and creates links on direct browser INSERT/UPDATE paths. Pre-emption scenarios identified in the 2026-12-12 coexistence investigation apply: inline linking, F56 retry, the admin retry path, direct `service_role` DML, deferred backdated delivery, reversed-pair deadlocks, lock coupling, and dismissal/recreation. This is a coexistence concern with approved OD-2/LD-1 architecture. It does **not** authorize disabling or replacing the trigger.
- **F20 attachments.** The baseline `request_attachments` and `storage.objects` policies are live and the F20 replacements are absent. The hosted INSERT check is only `auth.uid() = user_id`, which is the configuration the recorded security finding describes; exploitability on hosted is not runtime-verified. The F20 plan's assumed predecessor state differs from hosted, so local and disposable verification must be repeated against a hosted-equivalent predecessor before a Drizzle port is authorized. Approval of Approach A does not authorize a port or a deployment.
- **`user_roles`.** The baseline `Admins can manage role records` (ALL) policy is live; the F16 split policies are absent. Observation only: the hosted policy contains no AAL condition; no existing decision addresses this.
- **F24.** Out of scope; objects absent under inspected names.
- **EXECUTE and DEFINER exposure.** All DEFINER functions are owned by `postgres`, which has BYPASSRLS (earlier owner-supplied observation). `authenticated` can call both retry functions, which are gated internally. `f5_tracked_fields` and `update_updated_at_column` are PUBLIC INVOKER functions. A matching hash does not make a function body safe; each still needs review against D340 and OD-2 Q1.
- **TRUNCATE privilege.** Confirmed on the Q6 table and role pairs, and RLS does not govern it. Reachability depends on the connection path and is not shown through PostgREST. MAINTAIN status is not established.
- **Row access versus grants.** `anon` and `authenticated` rely entirely on RLS for row-level operations on `financial_requests`. Grants alone do not establish effective access.
- **Application call sites.** RPCs not found on hosted are called through untyped casts (`src/lib/workflow/initialize-workflow.ts:165,250`; `src/lib/workflow/run-initialize-workflow.ts:76-78`; `src/lib/workflow/record-approval-decision.ts:36-49`). Runtime behaviour is unverified.

## 6. Open owner decisions

All remain open (U):

- Per-migration disposition of every Supabase-only feature. The section 4 categories are proposals only.
- Final baseline, helper, grant and RLS reconciliation beyond the two decisions in section 6.1, including the explicit Drizzle-path baseline record, platform prerequisites, the broad default grants and TRUNCATE/MAINTAIN.
- Fresh-environment reconstruction design and verification for the Drizzle path: separate outstanding work, requiring separate authorization.
- Status guard and trust-anchor treatment.
- F19 provenance and PV-5/PV-6/PV-7.
- U9/U10 and D271/D278/D309 paths. U22 is decided.
- D340 final names, signatures and context schema.
- LD-2 through LD-8, D211, D298.
- F56/F6 transition and F5 audit-recovery continuity.
- Existing queue rows, links, half-pairs, legacy events and audit records.
- Direct `service_role`/admin access and cross-worker behaviour.
- Treatment of application code that calls absent RPCs.
- F20 attachment authorization: authorization of re-verification against a hosted-equivalent predecessor, of a Drizzle-path port and of any hosted deployment; U-1, U-2, U-3 (a–d), U-4, U-5, U-6, U-8, U-10; reconciling U-6's recorded status with the owner's read-only inspection.
- F16 policy fixes and F13 audit-history policies: disposition, given that neither is applied on hosted.
- F24 remains out of scope unless separately authorized.

None is resolved by the hosted database happening to have one implementation active.

### 6.1 Owner-confirmed baseline decisions (A)

The project owner confirmed these two decisions during the OD-1 baseline review:

| Baseline file | Owner decision |
|---|---|
| `supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql` | Retain unchanged as the canonical historical definition of the foundational schema. Existing hosted objects are not to be recreated or replayed. |
| `supabase/migrations/20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql` | Retain unchanged in Git as historical evidence, but exclude it from the proposed fresh-environment execution baseline. |

- Neither decision authorizes implementation, migration execution, SQL or hosted changes.
- Neither decision approves the proposed Drizzle-path baseline record, any other migration disposition, or the reconciliation of the Supabase and Drizzle migration histories, which remain **unreconciled**.
- Fresh-environment reconstruction design and verification remain separate outstanding work.
- (I) The Drizzle migration-history hash comparison (section 3.1.2) is a separate verification item, not a condition of these two decisions.

## 7. Suggested reconciliation sequence

1. **Close evidence gaps (read-only):**
   - (closed) comparison of the complete recorded `schema_migrations` `statements` content with the repository baseline files: matched by byte length and MD5 (section 3.1.1). Why the version strings differ from the filename timestamps remains unknown and is not answerable by content comparison;
   - (closed) exact comparison of the hosted Drizzle migration hashes against the repository file hashes: hosted rows 1–12 match `0000`–`0011` and their journal `when` values, individually verified (section 3.1.2). The tracking table stores hashes, not SQL, and the match does not establish current object definitions;
   - remaining function hash comparisons (`f5_log_*`, F6 profile helpers, `update_updated_at_column`, F10, F11; section 3.3.1);
   - MAINTAIN and any further privilege enumeration;
   - a non-`public` schema inventory for possible renamed equivalents.
   - Runtime behaviour (for example, whether the documented attachment defect is reproducible on hosted) is outside read-only catalog inspection and would require separately authorized behavioural verification.
2. **Owner decisions:** the Drizzle-path baseline record (the two baseline-file decisions are recorded in section 6.1), per-migration dispositions, trust-anchor model.
3. **Documentation:** record approved dispositions under OD-1. Prerequisite 14 remains as is until then.
4. **Design:** D340 objects; trusted entry points (a)–(d); the LD-1 worker (LD-2 to LD-8); the legacy F6/F56 transition and F5 recovery continuity; grant and RLS hardening.
5. **Verification design** in a disposable environment (FU70 baseline, kept distinct from the FU70 follow-up). Fresh-environment reconstruction design and verification for the Drizzle path, informed by the section 6.1 decisions, is separate outstanding work requiring separate authorization.
6. **Only then** consider implementation authorization.

## 8. Scope statement

- Claude did not execute SQL and did not access the hosted database. The project owner manually ran Q0–Q10 as read-only queries in Lovable SQL Editor on 2026-12-12, and subsequently the follow-up read-only queries Q4a–Q4c, Q5a–Q5e, the `schema_migrations` follow-up, the final `schema_migrations` content comparison and the `__drizzle_migrations` hash comparison, and supplied the results. No hosted observation was independently obtained by Claude.
- No write operations, migrations, implementation or deployment were authorized or performed by Claude during this assessment.
- During the original assessment period, before its publication, no repository files were changed, no tests, builds or migrations were run, nothing was staged, committed, pushed or deployed, and no credentials or environment variables were read. Local computation was limited to SHA-256 hashes of the Drizzle and baseline migration files, MD5 hashes of function text, reading the journal, and read-only inspection of Git history. These statements cover the original assessment period only, not the later, separately authorized documentation-only publication and update of this document.
- The original assessment did not authorize its own recording in the repository. The project owner subsequently gave separate documentation-only authorization for its publication and for the current update. Neither authorization extends to implementation, migrations, database or hosted changes, or deployment.
- **Limitations:** hosted facts are limited to the owner-supplied results; policy results describe catalog configuration, not effective access or runtime reachability; the tracked baseline rows' recorded content matches the repository files by byte length and MD5 (a practical check, not a proof against hash collisions), but how their versions were assigned is unknown; the Drizzle hashing rule is from knowledge, not verified from the project's own runner implementation, and the `0000`–`0011` matches are interpreted under that rule; the Drizzle tracking table stores hashes, not SQL, so no hosted Drizzle SQL was retrieved or compared; matching migration-history hashes do not establish that current hosted objects all reflect those migrations; TRUNCATE reachability and MAINTAIN status are not established; name-based searches do not prove absence under other names or schemas; the migration histories remain unreconciled.

## Appendix: correction log (review pass, 2026-12-12)

The assessment as first returned was corrected before recording:

1. **Q10 count.** Corrected to 11 relations + 21 functions = 32 records. The Q10 records are described as relations, because the query included `relkind IN ('r','p','v','m')` without returning `relkind`.
2. **TRUNCATE.** Restated as a confirmed Q6 table-level grant with the exact Q6 role and table pairs. Stated that RLS does not govern it. Distinguished the privilege from reachability through a connection path, which is not shown via PostgREST. Separated the MAINTAIN question.
3. **Migration hashes.** Timestamp alignment is described as alignment only, not byte-for-byte equality or intact effects. Hash comparison is stated as outstanding.
4. **Q5.** Kept unassessed as an evidence gap. The repository-only F20 migration is distinguished from hosted evidence. (Superseded by the update pass below, after the detailed Q5 results were supplied.)
5. **Scope statement.** Claude's lack of SQL and hosted access is separated from the owner's manual read-only Q0–Q10 execution. Claude authorized and performed no writes, migrations, implementation or deployment.
6. **Conservative wording.** Attribution is qualified by body hash. F10/F11 is "exact version not established". Absences are qualified as under inspected names and patterns. Grants do not imply effective row access. The legacy-trigger concern does not authorize disabling or replacing it. The histories remain unreconciled.

## Appendix: update pass (detailed Q4/Q5 and tracked-version evidence)

1. **Q4.** Replaced the summary-only description with the detailed policy inventory (Q4a–Q4c), compared with repository definitions by expression meaning rather than by name.
2. **Q5.** Replaced the statement that detailed storage-policy output was unavailable. Recorded that the four baseline `storage.objects` policies are present, the three F20 replacements are absent, RLS is enabled on `storage.objects`, and the private `request-attachments` bucket has no configured file-size or MIME-type restriction.
3. **F20.** Recorded that the F20 attachment remediation is not applied at catalog level; that its plan's assumed predecessor state differs from hosted, so local and disposable verification must be repeated against a hosted-equivalent predecessor before a Drizzle port is authorized; and that approval of Approach A for local and disposable verification does not authorize a port or a deployment. All open F20 items are preserved.
4. **Tracked versions.** Added section 3.1.1: the hosted rows' recorded SQL prefixes are consistent with the repository baseline files; exact correspondence and byte-for-byte equality remain unverified; empty `name` fields establish no UUID-based link; `created_by` identifies the recorded creator value only.
5. **Boundaries.** All results remain owner-supplied catalog observations; no migration disposition is approved; nothing is authorized.

## Appendix: final tracked-version comparison

1. **Content comparison.** Recorded a subsequent owner-supplied read-only query on `supabase_migrations.schema_migrations`. Both rows have one `statements` element whose byte length and MD5 (exact and trimmed) equal the raw repository files: `20260428002920` ↔ `20260428002922_0ba291ef-…sql` (8322 bytes, `6b705c6abc6e01477ac4918b03722b80`); `20260428002942` ↔ `20260428002943_7cb0ab01-…sql` (445 bytes, `697f8713f31f664d9eff63aaad5cbfdd`); no carriage returns.
2. **Qualification replaced.** The earlier statement that exact correspondence and byte-for-byte equality remained unverified (update pass, item 4) is superseded. The match is recorded as a strong practical content-equivalence check, not a mathematical proof against hash collisions.
3. **Unchanged.** The reason the hosted version strings differ from the filename timestamps remains unknown. No proposed migration disposition changed, none is approved, and the Supabase and Drizzle migration histories remain unreconciled.

## Appendix: Drizzle `0000` hash comparison and baseline decisions

1. **Hash comparison.** Added section 3.1.2, which records a subsequent owner-supplied read-only query on `drizzle.__drizzle_migrations`. Hosted row 1 (`created_at` `1794977880135`, `hash` `14b522dffed0cc52b44e1ecba352b75d1e5378aa3b75809703251f111ba87881`) matches the repository `0000` file (1,111 bytes, MD5 `b5cdf98b5415627732d940e4d83c81c8`) and journal entry 0. Under the standard Drizzle SHA-256 convention, this strongly establishes that the hosted history records the repository `0000` migration as applied. The table stores hashes, not SQL, so no complete hosted SQL was retrieved or compared.
2. **Gap status.** The hosted hash-comparison gap is closed for `0000` only. It remains outstanding for `0001`–`0011`. The earlier "hash comparison is outstanding" statements (correction log, item 3; section 3.1) are superseded for `0000` only.
3. **Baseline decisions.** Recorded the two owner-confirmed decisions on `…002922` and `…002943` in section 6.1 and the section 4 baseline row. The Drizzle-path baseline record and every other disposition remain proposals; the migration histories remain unreconciled; fresh-environment reconstruction design and verification remain separate outstanding work; nothing is authorized.

## Appendix: Drizzle `0000`–`0011` migration-history comparison

1. **Comparison.** Used the `id`, `hash` and `created_at` values of all twelve rows from the same owner-supplied read-only result on `drizzle.__drizzle_migrations`. Each was compared individually with the journal entry and the raw-file SHA-256 of the corresponding repository migration. All twelve match in both hash and timestamp, with no mismatch, missing value or duplicate (section 3.1.2, twelve-row comparison).
2. **Gap status.** The hosted Drizzle migration-history hash-comparison gap is closed for `0000`–`0011`. The earlier "`0000` only" and "outstanding for `0001`–`0011`" statements (previous appendix, item 2) are superseded.
3. **Qualifications preserved.** The Drizzle SHA-256 convention is not verified from the project's own runner. The table stores hashes, not SQL. Matching history does not establish that current hosted objects all reflect the migrations; function versions not established in section 3.3 remain not established.
4. **Unchanged.** The section 6.1 owner decisions on `…002922` and `…002943` are unchanged. No other disposition is changed or approved. The Supabase and Drizzle migration histories remain unreconciled. Fresh-environment reconstruction design and verification remain separate outstanding work. Nothing is authorized.
