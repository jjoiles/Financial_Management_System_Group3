# F20 OD-1: Hosted-State and Migration Reconciliation Assessment (2026-12-12)

**Status:** Assessment record only. It supplements, and does not replace or amend, the owner-approved OD-1 decision recorded in `docs/F20_Event_Ordering_Design.md` (section 12, OD-1 row; section 13, prerequisite 14). It makes no owner decision of its own. Apart from recording the two owner-confirmed baseline decisions in section 6.1, it approves no migration disposition, and it authorizes no implementation, migration, SQL, database change, hosted change, test, verification run or deployment. Section 9 refines section 4 at behaviour level and is likewise proposal-only.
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

**Apart from the two owner-confirmed baseline decisions recorded in section 6.1, all dispositions in this table are proposals for owner review only. None is approved.** Several rows cover more than one behaviour or a broader span than intended; section 9.4 lists the scope corrections, and section 9 refines each row at behaviour level.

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

None is resolved by the hosted database happening to have one implementation active. Section 9.17 lists these as a prioritized, behaviour-level decision register.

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
2. **Owner decisions:** the Drizzle-path baseline record (the two baseline-file decisions are recorded in section 6.1), per-migration dispositions, trust-anchor model. Section 9.17 orders these; the fresh-environment baseline composition is downstream of the others (decision 13).
3. **Documentation:** record approved dispositions under OD-1. Prerequisite 14 remains as is until then.
4. **Design:** D340 objects; trusted entry points (a)–(d); the LD-1 worker (LD-2 to LD-8); the legacy F6/F56 transition and F5 recovery continuity; grant and RLS hardening.
5. **Verification design** in a disposable environment (FU70 baseline, kept distinct from the FU70 follow-up). Fresh-environment reconstruction design and verification for the Drizzle path, informed by the section 6.1 decisions, is separate outstanding work requiring separate authorization.
6. **Only then** consider implementation authorization.

## 8. Scope statement

- Claude did not execute SQL and did not access the hosted database. The project owner manually ran Q0–Q10 as read-only queries in Lovable SQL Editor on 2026-12-12, and subsequently the follow-up read-only queries Q4a–Q4c, Q5a–Q5e, the `schema_migrations` follow-up, the final `schema_migrations` content comparison and the `__drizzle_migrations` hash comparison, and supplied the results. No hosted observation was independently obtained by Claude.
- No write operations, migrations, implementation or deployment were authorized or performed by Claude during this assessment.
- During the original assessment period, before its publication, no repository files were changed, no tests, builds or migrations were run, nothing was staged, committed, pushed or deployed, and no credentials or environment variables were read. Local computation was limited to SHA-256 hashes of the Drizzle and baseline migration files, MD5 hashes of function text, reading the journal, and read-only inspection of Git history. These statements cover the original assessment period only, not the later, separately authorized documentation-only publication and update of this document.
- The original assessment did not authorize its own recording in the repository. The project owner subsequently gave separate documentation-only authorization for its publication and for the current update. Neither authorization extends to implementation, migrations, database or hosted changes, or deployment.
- Section 9 was prepared from read-only repository inspection (statement-boundary and guard scans of the migration files, and application call-site searches). Its executability classifications (section 9.3) are inferences from PostgreSQL behaviour and the assessed hosted-baseline model; no migration file was executed.
- **Limitations:** hosted facts are limited to the owner-supplied results; policy results describe catalog configuration, not effective access or runtime reachability; the tracked baseline rows' recorded content matches the repository files by byte length and MD5 (a practical check, not a proof against hash collisions), but how their versions were assigned is unknown; the Drizzle hashing rule is from knowledge, not verified from the project's own runner implementation, and the `0000`–`0011` matches are interpreted under that rule; the Drizzle tracking table stores hashes, not SQL, so no hosted Drizzle SQL was retrieved or compared; matching migration-history hashes do not establish that current hosted objects all reflect those migrations; TRUNCATE reachability and MAINTAIN status are not established; name-based searches do not prove absence under other names or schemas; the migration histories remain unreconciled.

## 9. Behaviour-level disposition register (proposed, not approved)

**Status.** This section refines section 4 at the level of individual behaviours. Apart from the two owner-confirmed baseline decisions (section 6.1) and the previously approved decisions cited with label A, every status below is a proposal, an open question or an evidence gap. It approves no disposition and authorizes no implementation, migration, SQL, database change, hosted change, verification run or deployment. It was prepared from read-only repository inspection at commit `1390ae0`, using the hosted observations already recorded in section 3. Line ranges are exact SQL statement boundaries in the repository files.

### 9.1 Labels, status values and models

**File labels (R).**

| Label | File | Label | File |
|---|---|---|---|
| S1 | `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql` | S13 | `20261115200000_f13_audit_permissions.sql` |
| S2 | `20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql` | S14 | `20261115210000_f13_audit_policy_helper_fix.sql` |
| S3 | `20261015120000_f22_data_validation_gateways.sql` | S15 | `20261119030549_f19_2_workflow_integrity.sql` |
| S4 | `20261015130000_f5_automated_data_logging.sql` | S16 | `20261119072711_f19_2_decision_status_guard.sql` |
| S5 | `20261015140000_f6_automated_record_linking.sql` | S17 | `20261119120000_f21_rbac_backend_authorization.sql` |
| S6 | `20261016120000_f4_automated_metadata_generation.sql` | S18 | `20261119120100_f19_5_4_1_security_hardening.sql` |
| S7 | `20261113160000_f16_sla_stage_tracking.sql` | S19 | `20261119130000_f19_5_4_2_event_provenance.sql` |
| S8 | `20261113233242_f16_approval_decisions.sql` | S20 | `20261202120000_f20_attachment_authorization.sql` |
| S9 | `20261114011621_f16_fix_role_read_policies.sql` | S21 | `20261203190000_f24_reviewer_assignments.sql` |
| S10 | `20261114012543_f16_fix_request_access_policies.sql` | S22 | `20261203200000_f24_enforce_reviewer_assignment.sql` |
| S11 | `20261114030000_f16_stage_label_alignment.sql` | S23 | `20261203213000_f24_deadline_notifications.sql` |
| S12 | `20261115190000_f13_audit_event_recording.sql` | S24 | `20261203220000_f24_email_outbox.sql` |

S-files are in `supabase/migrations/`. D0–D11 are `drizzle/migrations/0000`–`0011`.

**Status values.**
- **Owner-confirmed:** an owner decision is recorded.
- **Proposed:** a section 4 proposal exists, not approved.
- **Unresolved:** no proposal or decision covers it.
- **Unknown:** cannot be established from current evidence.

**Evidence.** "Hist" is migration-tracking evidence (section 3.1). "Obj" is current hosted object evidence (sections 3.2–3.10). "Obj absent" means absent under the names and patterns inspected. A Hist match means recorded as applied; it does not establish current object state.

**P-H, the assessed hosted-baseline model.** A model built from three sources: S1, D0–D11, and the catalog observations recorded in this assessment (sections 3.1–3.10). It is not a verified description of the whole hosted database. Its parts have different evidence status:

- **(H)** Tracking-table matches and catalog observations of the objects inspected.
- **(R)** The objects S1 and D0–D11 define.
- **(I)** The assumption that objects not inspected (constraints, columns, indexes, default ACLs, non-`public` schemas) are as those migrations define them, and that nothing was changed outside migration tooling.

Every section 9.3 "fails" or "would execute" entry is an inference about P-H. None is an observation of hosted. **P-F** (S1, then the Drizzle journal, in a fresh environment) would match P-H only where that inference holds.

**Other recorded executions (R).**
- A disposable run on 2026-12-03 recorded "all 20 `supabase/migrations`" (S1–S20), then D1 and D2, as its applied baseline (`docs/F20_Event_Ordering_Design.md`, sections 14.1 and 14.2). Per-file output is not in the repository.
- An F12 disposable run applied the 16 Supabase files present at that commit (`docs/F12_Verification_Report.md`, Variant A).
- No committed record shows S21–S24 being executed.

### 9.2 Retention, location and execution eligibility

The two owner-confirmed baseline decisions (section 6.1), verbatim:

- `supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql`: "Retain unchanged as the canonical historical definition of the foundational schema. Existing hosted objects are not to be recreated or replayed."
- `supabase/migrations/20260428002943_7cb0ab01-fa14-4d47-9196-418887c715a6.sql`: "Retain unchanged in Git as historical evidence, but exclude it from the proposed fresh-environment execution baseline."

Both quotations are character-for-character identical to section 6.1. The decisions are not recorded in the OD-1 row of `docs/F20_Event_Ordering_Design.md`; section 6.1 is their only repository record. The owner's original statement introduced each decision with the file version and a colon, followed by lowercase "retain"; section 6.1 records the same words and punctuation with an initial capital "Retain". No word of either decision is paraphrased or added here.

These answer Q-R for S1 and S2, and Q-E for S2 only. They do not address Q-L for either file.

| Question | S3–S24 status | Decision required |
|---|---|---|
| Q-R: retained as historical evidence? | S3–S24 are currently in Git history; this is their present state, not a decision. Unresolved: whether they are formally designated as retained historical evidence. Any later decision to stop carrying a file would be a separate, forward repository change (a new commit that deletes or moves it). Such a change would not remove the file from existing history, and **rewriting shared history is not a proposed option** | Whether to designate S3–S24 as retained historical evidence. Any later forward removal is a distinct decision |
| Q-L: inside or outside the active `supabase/migrations` directory? | Unresolved. Moving a file is a forward repository change; it does not affect Q-R or Q-E | Leave in place, move, or mark. Not answerable from the repository: whether any tooling treats files in that directory as pending |
| Q-E: eligible to execute in a fresh environment? | Unresolved. No S3–S24 file is in the currently proposed composition (B-3). That composition is itself downstream of these Q-E answers (decision 13, section 9.17) | Per file, informed by section 9.3 |

An answer to one question does not settle the others. Retaining a file as evidence does not make it eligible for execution, and moving it does not remove it from history.

**D0–D11.** Unresolved: confirm that applied Drizzle files are immutable and that changes are made by forward migrations. (I) Editing an applied file would invalidate its recorded hash (section 3.1.2).

### 9.3 Executability classification

**Method.**
- (R) A statement scan of each file found unguarded `CREATE` and `ADD CONSTRAINT` statements, renames, and references to objects created outside the file.
- (I) Failure points are inferred from standard PostgreSQL behaviour and from absence under the names inspected (section 3).
- No file was executed.

**Three separate questions.** The table answers each one in its own column:

1. **Replay after a partial failure on P-H.** This applies only to files that fail partway through on P-H.
   - (R) No S-file contains its own `BEGIN` or `COMMIT`.
   - Whether statements before the failure point persist depends on how the file is executed, in one transaction or statement by statement. That is **not established**.
   - The column therefore states what would remain if those statements were not rolled back, and what a replay would then do. It assumes neither rollback nor persistence.
2. **Repeatable after a successful run on its intended predecessor.** The intended predecessor is S1 through the preceding S-file in version order. That sequence is recorded as applied for S1–S20 in the 2026-12-03 run (section 9.1); no record exists for S21–S24. "Yes" means a second run on the state the first successful run produced would raise no SQL error (I, from the statement scan). For a file that fails on P-H, this column describes its intended predecessor, not P-H.
3. **Semantic or application effect.** Whether running the file, or running it again, changes intended behaviour. Mechanical repeatability does not imply semantic safety.

| File | First run on P-H (assessed model) | Replay after a partial failure on P-H | Repeatable after a successful run on its intended predecessor? | Semantic or application effect |
|---|---|---|---|---|
| S1 | Fails (I) at 1-1 (type exists) | No partial state: it fails at its first statement, and a replay fails at the same point | No: unguarded types, tables, policies, indexes and triggers (1-230) | Existing hosted objects are not to be recreated or replayed (section 6.1) |
| S2 | Would execute (I): REVOKE of a privilege that is not held is not an error | Not applicable: no failure point on P-H | **Yes:** REVOKE statements are repeatable | **Not semantically safe after D0.** S2:3 and S2:7 revoke the `authenticated` EXECUTE that D0:32-33 grants. The repository records that this revocation previously produced error `42501` during RLS evaluation (`docs/F12_Verification_Report.md`). Whether it would do so on the current hosted state is not verified: it depends on current grants and on which live policies call the helpers. Excluded from the fresh-environment baseline by the S2 owner decision. Replay on hosted is not addressed by either owner decision and has no proposal |
| S3 | **Unknown:** would fail at 60-74 if any of its constraint names already exists; presence not inspected | If it fails at 60-74 and 14-56 persisted: the normalization function and trigger are live. A replay re-runs 14-56 (guarded) and fails at 60-74 again | No: 12 unguarded `ADD CONSTRAINT` (60-97) | Would enforce new rules on new writes |
| S4 | Would execute (I) | Not applicable | Yes | Replaces D11, D6 and D3 logging functions with inline versions |
| S5 | **Fails (I):** at 19-37 if the FK names exist (Unknown), otherwise at 143-156 (duplicate policy name created by D3:228-241; H: present, section 3.5) | A failure within 19-37 leaves at most the FKs added before the failing statement, and a replay fails at the first FK that then exists. A failure at 143-156 with 19-139 persisted would leave: the FKs (19-37); the indexes and column (39-46); the S5 versions of both profile-linking functions and their triggers (48-66, 90-118); the backfill updates (70-87); and the guarded `request_links` statements (122-139). A replay would then fail at 19-21 (FK already exists) | No: unguarded policies (143-156, 160-162) and FKs (19-37) | Would add FKs, replace profile-linking functions and backfill data before failing |
| S6 | **Unknown:** fails at 171-180 if the constraint exists | If it fails at 171-180 and 21-167 persisted: the metadata enforce and sync functions and triggers are live. A replay re-runs 21-167 (guarded) and fails at 171-180 again | No: unguarded `ADD CONSTRAINT` (171-180) | Adds metadata triggers and constraint |
| S7 | Would execute (I) | Not applicable | Yes | Creates or replaces objects only; no live object is replaced (I) |
| S8 | Would execute (I: PL/pgSQL bodies resolve tables at run time) | Not applicable | Yes | Creates or replaces objects only; no live object is replaced (I) |
| S9 | **Fails (I)** at 57-64: `f16_is_admin_or_reviewer()` (line 63) does not exist without S7 | If 21-55 persisted: `f16_is_admin` exists, and 53-55 has dropped the live baseline policy "Users can view their own profile" (S1:117-119). A replay re-runs 21-55 (guarded) and fails at 57-64 again | No: unguarded policies (93-99, 101-110, 112-118) | Would replace live `profiles` and `user_roles` policies. A partial failure could leave the `profiles` SELECT policy dropped |
| S10 | **Fails (I)** at 21-28: the same helper (line 27) | If 17-19 persisted: the live baseline policy "Requesters can view their own requests" (S1:139-141) has been dropped. A replay re-runs 17-19 (guarded) and fails at 21-28 again | Yes | Replaces live baseline policies with F16 variants. A partial failure could leave the `financial_requests` SELECT policy dropped |
| S11 | Would execute (I) | Not applicable | Yes | Creates or replaces objects only; no live object is replaced (I) |
| S12 | Would execute (I) | Not applicable | Yes | Replaces D11's logger |
| S13 | Would execute (I) | Not applicable | No: unguarded policy (13-27) | Removes the baseline `workflow_events` INSERT policies and client table privileges. Would remove the client insert of `workflow_initialized`/`workflow_failed` that application code issues (`src/lib/workflow/run-initialize-workflow.ts:251-254`). That insert is in `runInitializeWorkflow`, which is re-exported (`src/lib/workflow/initialize-workflow.ts:7`) but has no non-test caller in `src`. Whether it is reached at run time is not established from the repository |
| S14 | **Fails (I)** at 9-11: `f16_can_view_approval_stage` does not exist without S7 | 5-7 drops a policy that is absent on P-H, so no live object changes. A replay fails at 9-11 again | Yes | — |
| S15 | **Fails (I)** at 12-13: `approval_stage_tracking` does not exist without S7. With S7, success depends on the 39-79 preflight data | If 9-10 persisted: `financial_requests.workflow_revision` exists. A replay re-runs 9-10 (guarded) and fails at 12-13 again | No: unguarded constraints (84-86, 91-109); data update (15-17) | A partial failure could leave a new `financial_requests` column |
| S16 | Would execute (I) | Not applicable | Yes | Adds a second, conflicting status guard. (I) Approved/rejected transitions would also fail at run time where R4 reads the absent stage table |
| S17 | Would execute (I) | Not applicable | Yes | Replaces D0 helper bodies |
| S18 | **Fails (I)** at 120-127: three named tables do not exist without S7/S15 | If 62-114 persisted: the `created_at` assign and guard functions and both triggers are live on `financial_requests`. A replay re-runs 62-114 (guarded) and fails at 120-127 again | Yes, on its intended predecessor (S7 and S15 present): every statement is guarded, a REVOKE, or an `ALTER DEFAULT PRIVILEGES`, including those inside the 156-170 `DO` block | A partial failure could make `financial_requests.created_at` database-controlled and immutable without any of the file's privilege changes |
| S19 | Would execute (I) | Not applicable | Yes | Adds the provenance guard. Would reject the client insert of `workflow_initialized`/`workflow_failed` described for S13; the same reachability limitation applies |
| S20 | Would execute (I). Drops before it creates, so that it can be reapplied in a disposable verification database (S20:30-31); not authorized for the Drizzle path | Not applicable | Yes | Replaces live attachment and storage policies |
| S21 | **Fails (I)** at 82-112: FK to the absent stage table (line 86) | If 17-75 persisted: `reviewer_queue_assignments` and its two indexes exist. A replay would then fail at 17-60 (table already exists) | No: unguarded tables, indexes, policies and triggers | A partial failure could leave an F24 table on the Drizzle path |
| S22 | **Fails (I)** at 11-17: function absent without S8 | No partial state: it fails at its first statement, and a replay fails at the same point | No: rename (11-17) | — |
| S23 | **Fails (I)** at 45-84: FK to the absent stage table (line 53). The 20-36 check needs `pg_cron` (I: present, section 3.10) | If 20-38 persisted: only the line 38 grant (`GRANT USAGE ON SCHEMA cron TO postgres`) has effect. A replay fails at 45-84 again | No: unguarded tables, indexes and policies | — |
| S24 | **Fails (I)** at 46-84: FK to the absent `f24_notifications` (line 50). Statement 14 (`CREATE EXTENSION IF NOT EXISTS pg_net`) would run first; the 16-37 checks need Vault (Unknown), and the file fails there instead if Vault is absent | If 14-39 persisted: statement 14 (I: `pg_net` already present) and the line 39 schema-usage grant. A replay fails at the same point again | No: unguarded table and index | — |

**On its own Supabase predecessor sequence** (each file run after S1 to its predecessor):
- S1–S20 are recorded as applied in the 2026-12-03 disposable run (section 9.1). The repository records only the baseline used, not per-file output.
- S21–S24 have no committed record of execution and need `pg_cron`, `pg_net` and Vault.
- Column 4 describes this predecessor. Columns 2 and 3 describe P-H.

Running on some predecessor state does not make a file eligible for the authoritative path. That requires a per-file Q-E decision (section 9.2).

### 9.4 Scope corrections to section 4 rows

| Section 4 row | What it literally cites | What it actually covers | Correction |
|---|---|---|---|
| F16 approval stages | `20261113160000`–`20261203200000` | 16 files: S7–S22, including F13 (S12–S14), F19 (S15, S16, S18, S19), F21 (S17), F20 (S20) and F24 (S21, S22) | Limit it to S7, S8 and S11, plus S15:1099-1227 and S15:1230-1560 |
| F24 | `20261203190000`–`20261203220000` | S21–S24 | Correct, but S22 is also in the F16 row ("Port or redesign" vs "Leave unapplied") |
| F13 audit recording and permissions | S12, S13, S14 | Logging (S12) and permissions (S13, S14) | Split into L-3/L-4 and W-3/W-4 |
| F6 linking and queue | D `0003`–`0007`; S5 | Also D3's F5 logging, D6's F5 durable audit (which has its own row), D5's `workflow_events` policies, S5's FKs and backfill, and the profile helpers (which have their own "Retain" row) | Split into K-1 to K-8, L-4 to L-6 and W-6 |
| F5 durable audit | D6, D8 | Also D6:131-148 (`f6_add_link` and its revoke) | K-7 is the single owner of D6:131-145 and D6:148 |
| Drizzle status guard | D10, D11 | Also D11:35-67 (`f5_log_financial_request`) | Assign D11:35-67 to L-4 |
| Baseline | S1, S2 | Also baseline policies that other rows propose to replace (F16, F13, F20) | The owner decisions cover the files, not end-state policy authority (B-3, B-8 to B-10, W-1, A-1, A-4) |
| F22 / F4 | S3, S6 | Two features | Split into V-1 to V-3 |
| W5 claim | S15:`290-527` | Starts mid-table; omits the first helper and the completion function | S15:189-214 and S15:283-704 |
| W6 amendment | S15:760; S16:49 | Omits the amendments table | S15:710-1093; S16:49-391 |
| F19 status guard | S16:527 | Trigger line only | S16:397-530 |
| `has_role` / `is_admin_or_reviewer` | S17:13-60 | Omits S17:61-69 | Add B-6 |
| F20 attachment authorization | Whole S20 | Policies plus privilege revokes; the revokes overlap grant reconciliation | Split into A-2, A-3 and A-4 |

**Not specifically addressed by any row** (the F16 range row covers S7–S22 only by literal span):
- S4 (all statements).
- S5:19-46 and S5:70-87.
- S15:9-179 and S15:189-214.
- S17:65-69.
- S18:120-170 and S19:154-155.
- S1:117-150 as end-state questions.
- D3:1-149 (the F5 part).
- D5:46-50.
- D11:35-67.
- Platform prerequisites, default ACLs and out-of-band jobs.

### 9.5 Baseline effects and authorization helpers

| ID | Source and lines | Behaviour or object | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| B-1 | S1:1-230 | File retention; existing hosted objects not recreated or replayed | — | Hist: content-matched row (version differs, section 3.1.1). Obj: tables, policies and bucket present | **Owner-confirmed** | — |
| B-2 | S2:1-7 | File retention; exclusion from the fresh-environment execution baseline | Net effect superseded by D0:30-33 | Hist: content-matched row. Obj: helper grants match D0 plus `service_role` (Q9) | **Owner-confirmed** | — |
| B-3 | S1:1-230 | Execution of S1 in a fresh environment, followed by the Drizzle journal | — | P-F is proposed (section 4 baseline row; OD-7a) | Proposed | Approve the fresh-environment baseline composition and record. This is downstream of decisions 1, 2, 4–12 and 15 (decision 13, section 9.17). Inputs: S1, then the Drizzle journal, plus section 9.16 items X-1 to X-5 |
| B-4 | S1:86-107; D0:1-33 | Original helpers, replaced by D0 bodies and grants | D0:1-33 | Hist: S1 and D0 recorded. Obj: live body MD5 = D0 (section 3.3) | Proposed ("Retain D") | Confirm D0 as the authoritative helper definitions |
| B-5 | S17:13-62 | F21 helper bodies and grants | D0 (same intent, different text) | Hist: none. Obj: live bodies differ from F21 hashes (section 3.3) | Proposed ("retire S F21") | Confirm S17's effects are excluded from the Drizzle path |
| B-6 | S17:65-69 | `ENABLE ROW LEVEL SECURITY` on five tables; a no-op after S1:69-73 | — | Obj: RLS enabled on all 11 tables (section 3.2) | Unresolved | Confirm no action |
| B-7 | Cross-cutting; owns no SQL. Refers to S2:1-7 (B-2), D0:30-33 (B-4), S17:56-62 (B-5) | Effective helper EXECUTE model, including `service_role` | — | Obj: `authenticated` and `service_role` hold EXECUTE (Q9). The `service_role` grant comes from neither history (I: default ACL) | Unresolved | Whether `service_role` EXECUTE is intended, and how it is recorded |
| B-8 | S1:1-84, 109-115, 225-230 | Types, tables, RLS enablement, `updated_at` function and triggers, indexes (duplicates noted in L-1 and K-3) | — | Obj: tables present; `update_updated_at_column` hash not supplied; indexes not inspected | Proposed (section 4 baseline row: explicit Drizzle-path baseline record and remaining reconciliation) | Confirm these as end-state foundational objects |
| B-9 | S1:117-137 | `profiles` and `user_roles` policies, including `Admins can manage role records` (ALL) with no AAL condition | — | Obj: live (section 3.5) | File Owner-confirmed; **end state Unresolved** (F-6 proposes replacement) | Whether role management requires AAL2; keep or replace |
| B-10 | S1:139-150 | `financial_requests` SELECT, INSERT and UPDATE policies | — | Obj: live (section 3.5) | File Owner-confirmed; **end state Unresolved** (F-7 proposes replacement) | Keep or replace; feeds G-3 |

### 9.6 Status guard: S16 versus D11

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| G-1 | S16:397-530 | `f19_guard_request_status` and trigger `zz_f19_guard_request_status`, BEFORE INSERT OR UPDATE. Status changes allowed only for the table owner; approved, rejected and completed are final; under_review → submitted allowed; decisions need a completed final stage | D11:1-33, bound by D10:51-53 | Hist: S16 none; D10 and D11 recorded. Obj: `zz_` trigger absent; Drizzle guard present and enabled; body = D11 (sections 3.3, 3.4) | Proposed (alternatives: "Retire / leave unapplied, or redesign") | Choose one model for each of: approved/rejected → completed; under_review → submitted; `service_role` and maintenance exemption; stage-backed decisions; table-owner identity versus `auth.uid()`/AAL2 trust |
| G-2 | D10:1-53; D11:1-33 | Drizzle guard: AAL2, role check, administrator-only self-review, AAL1 Start Review exemption | — | Obj: as G-1. AGENTS.md records the project rule | Proposed ("Retain as the existing project rule"; trust-anchor review open) | Confirm D11 as authoritative, and the scope of the trust-anchor review |
| G-3 | Cross-cutting; owns no SQL. Refers to S1:143-145 (B-10), D10:51-53 (G-2), S16:526-530 (G-1) | Insert-time status: the Drizzle trigger fires on `UPDATE OF status` only; S16 also checks INSERT; S1:143-145 checks only `auth.uid() = user_id` | None for INSERT | (I) At catalog level, an authenticated insert with a status other than `submitted` is not blocked by any guard. Not runtime-tested | Unresolved | Whether request creation must be restricted to `submitted`, and by which mechanism |

### 9.7 `workflow_events` write model: S13, S14 and S19 versus D5

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| W-1 | S1:164-187 | Baseline SELECT policy and two permissive INSERT policies | Kept; D5 adds restrictive policies | Obj: live (section 3.5); `authenticated` holds all seven listed privileges (section 3.6) | File Owner-confirmed; **end state Unresolved** | Whether client INSERT stays permitted, and for which event types and actors |
| W-2 | S10:91-141 | F16 variants of the three `workflow_events` policies | — | Obj absent | Proposed ("Retire or redesign") | Retire or redesign |
| W-3 | S13:7-48 | Drops INSERT, UPDATE and DELETE policies; `REVOKE ALL`; `GRANT SELECT` | Conflicts with D5:23-25 (client INSERT kept, except `record_linked`) | Hist: none. Obj: not applied. (R) Application code inserts `workflow_initialized`/`workflow_failed` directly (`src/lib/workflow/run-initialize-workflow.ts:251-254`), in a function with no non-test caller in `src`; runtime reachability not established | Proposed ("Redesign", D309, D340) | Target write model, including how that direct insert is handled |
| W-4 | S14:5-19 | SELECT policy using `f16_can_view_approval_stage` | — | Obj absent. Requires S7:134-173 | Proposed ("Redesign"); dependency on F-2 unresolved | Whether audit read access depends on any F16 helper |
| W-5 | S19:69-148 | Provenance guard: rejects reserved event types from non-owners and forces `source`, actor and `created_at` (reserved list in 69-140) | None | Obj absent. (R) The reserved list includes the two event types the application code inserts. (R) S19's header comment assumes INSERT policies that S13:30-34 drops | Proposed ("Redesign", D340 writer model) | Provenance model; PV-5, PV-6, PV-7 |
| W-6 | D5:12-25 | Restrictive `record_linked` SELECT and INSERT policies | — | Hist: D5 recorded. Obj: present (section 3.5) | Proposed (within the F6 row, "Redesign or retire") | Keep as part of the chosen model, or replace |

### 9.8 Audit logging: S4 and S12 versus D6 and D11

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| L-1 | S4:20-24 = D3:1-5 (refers to S1:230) | `workflow_events` indexes; the first duplicates S1:230 | D3:1-5 | Obj: indexes not inspected → **Unknown** | Unresolved | Keep or remove the duplicate (forward migration) |
| L-2 | S4:28-38 = D3:7-17 | `f5_tracked_fields`, 11 fields, identical text | D3:7-17 | Obj: present; hash not supplied; an identical body cannot be attributed (section 3.3.1) | Unresolved | Confirm the tracked-field set |
| L-3 | S12:5-25 | Adds `user_id` and `request_number` to the tracked fields | None | Obj: hash not supplied → live set **Unknown** | Proposed ("Redesign") | Whether ownership and request-number changes must be audited |
| L-4 | S4:40-121, 174; S12:27-169; D3:19-98, 148; D6:87-117, 146; D11:35-67 | `f5_log_financial_request`: inline (S4), inline with `actorRoles` (S12), durable (D6), durable with `selfAction` (D11); trigger bound at D3:95-98 | D11:35-67 | Hist: D3, D6, D11 recorded. Obj: trigger bound; body hash not supplied → live version **Unknown** | S4 Unresolved; S12 Proposed; D11 version Unresolved | Authoritative logger; whether `actorRoles` is required |
| L-5 | S4:123-171, 175; D3:100-146, 149; D6:119-129, 147 | `f5_log_request_attachment` | D6:119-129 | Obj: present; hash not supplied → **Unknown** | S4 Unresolved; D6 Proposed | Confirm the D6 version |
| L-6 | D6:1-85; D8:1-14 | `f5_audit_records`, `workflow_events.audit_record_id`, deliver, record and retry functions; `created_at` backdating (D6:39-41); fail-closed capture (D8) | — | Hist: D6, D8 recorded. Obj: table present; three function hashes match (section 3.3); column not inspected | Proposed ("Redesign under OD-2"; recovery continuity separate) | How D6/D8's deferred, trapped delivery and D6:39-41 backdating are made to conform to approved OD-2 Q1 for protected events; how pending evidence is treated under D186; recovery continuity |
| L-7 | D5:46-50 | Pins `search_path` on two F5 functions (46-47) and three F6 functions (48-50); later redefinitions set their own | — | Hist: D5 recorded | Unresolved | Confirm no action |

**OD-2 Q1 (A).** Owner-approved 2026-12-05 (`docs/F20_Event_Ordering_Design.md`, section 12, OD-2 row): "a protected business operation with a required audit event cannot commit unless that event is successfully recorded atomically in the same transaction". It is cited here unchanged and is not reopened or extended.

### 9.9 Linking: S5 versus D3, D6 and D7

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| K-1 | S5:19-37 | Five `auth.users` foreign keys, `NOT VALID` | None | Obj: constraints not inspected → **Unknown**. Debt item: `docs/DEBT_AND_RISK.md`, Item 20 | Unresolved | Adopt on the Drizzle path; validation and orphan handling |
| K-2 | S5:70-87 | Data backfill of `requester_profile_id` | None | Obj: data not inspected → **Unknown** | Unresolved | Whether a backfill is needed |
| K-3 | S5:39-46 = D3:151-156 (refers to S1:229) | Two indexes and the `requester_profile_id` column and FK; the index duplicates S1:229 | D3:151-156 | Obj: column and index not inspected → **Unknown** | Unresolved | Confirm; handle the duplicate index |
| K-4 | S5:48-66, 256 = D3:158-176, 335 | `f6_link_requester_profile` (identical) and trigger | D3:158-176 | Obj: trigger present; cannot be attributed by hash | Proposed ("Retain, pending hash check") | Confirm after the hash check |
| K-5 | S5:90-118, 257; D3:178-204, 336 | `f6_link_profile_to_requests` (bodies differ) | D3:178-204 | Obj: trigger present; hash not supplied → **Unknown** | Proposed ("Retain, pending hash check") | Confirm after the hash check |
| K-6 | S5:122-162; D3:206-245; D4:1-1; D5:1-10 | `request_links` table, indexes, RLS, policies and grants; narrowed dismissal | D3–D5 | Obj: present; dismissal expression = D5; grants match (sections 3.5, 3.6). (I) D3:228-241 would fail after S5:143-156 | Proposed ("Redesign or retire") | Dismissal, half-pairs and grants under LD-1 |
| K-7 | S5:165-192, 254; D3:247-274, 333; D5:27-45; D6:131-145, 148 | `f6_add_link` | D6:131-145 | Obj: hash = D6:131-145 (section 3.3) | Proposed (F6 row; also inside the F5 row's literal span) | Single assignment and disposition |
| K-8 | S5:194-252, 255; D3:276-331, 334; D7:1-84 | Inline linking, then queued jobs, processing and retry | D7 | Obj: hashes match D7; trigger present; F56 cron (section 3.10) | Proposed ("Redesign or retire the legacy path") | Coexistence with OD-2 and LD-1; F56 transition |
| K-9 | — | Existing links, half-pairs and queue rows | — | Aggregates only (section 3.10) | Unresolved (section 6) | Data disposition |

### 9.10 Privilege hardening: S18 and S19

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| P-1 | S18:62-114 | Database-controlled, immutable `financial_requests.created_at` | None | Obj absent | Proposed ("Redesign") | Adopt on the Drizzle path |
| P-2 | S18:120-127 | Revoke TRUNCATE, TRIGGER and REFERENCES on five tables. (I) Fails as written on P-H, where three of the tables do not exist | None | Obj: confirmed TRUNCATE grants (section 3.6) | Unresolved | Grant hardening for baseline tables |
| P-3 | S18:133-143 | Revoke `anon` DML; revoke `authenticated` DELETE on requests and UPDATE/DELETE on events | None | Obj: `anon` holds all seven listed privileges on `financial_requests` (Q6) | Unresolved | Same |
| P-4 | S18:149-153; S19:154-155 | `ALTER DEFAULT PRIVILEGES` for `postgres` in `public` | None (Drizzle grants per table) | Obj: default ACLs not inspected → **Unknown** | Unresolved | Default-ACL policy |
| P-5 | S18:156-170 | MAINTAIN revokes | None | MAINTAIN not enumerated → **Unknown** | Unresolved | Include or not |

### 9.11 Attachment authorization: S20

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| A-1 | S1:152-162 | Baseline `request_attachments` policies (INSERT checks only `auth.uid() = user_id`) | Live | Obj: live (section 3.5) | File Owner-confirmed; end state Proposed to be replaced | Through A-2 |
| A-2 | S20:44-112 | Three replacement `request_attachments` policies | None | Obj: absent (section 3.5) | Proposed ("Port" Approach A); Approach A approved only for local and disposable verification | Authorize re-verification against a hosted-equivalent predecessor, the Drizzle port and deployment; U-1, U-2, U-3 (a–d), U-4, U-5, U-6, U-8, U-10 |
| A-3 | S20:126-141 | `request_attachments` privilege revokes and MAINTAIN | None | Obj: `authenticated` holds all seven listed privileges (Q6) | Proposed (within F20), overlapping P-2 and P-3 | Handle in the F20 port or in grant hardening |
| A-4 | S1:189-223; S20:150-215 | Bucket and four baseline storage policies; three replacements | None | Obj: four baseline present, three absent; no size or MIME restriction (section 3.5) | Proposed ("Port") | Part of A-2 |
| A-5 | S20:78-79 (comment) | Assumes S10's `financial_requests` SELECT policy as the predecessor | — | Hosted uses S1:139-141 | Unresolved | Which predecessor state verification must assume |

### 9.12 F16, W5 and W6 dependencies

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| F-1 | S7:8-85 | `approval_stage_tracking` table, indexes, trigger, RLS | None | Obj absent. (R) Application code reads it (`src/hooks/use-sla-dashboard.ts:27`, `src/lib/requests-data.ts:101`, `src/lib/efficiency-data-loader.ts:79,89`) | Proposed ("Port or redesign"; F16 row as corrected in section 9.4) | Port, redesign or remove, and interim handling of application reads |
| F-2 | S7:97-173 | `f16_is_admin_or_reviewer`, `f16_can_view_approval_stage` | Overlaps D0 intent | Obj absent. Required by S9, S10, S14 | Proposed | Whether any F16 helper survives |
| F-3 | S7:179-248; S15:271-277 | Stage policies and CRUD grant, later locked down | None | Obj absent | Proposed | Final stage write model |
| F-4 | S7:262-389, 395-405; S11:1-132; S15:1099-1227 | Three versions of `f16_start_initial_approval_stage` | None | Obj absent. Application code calls it (`src/lib/workflow/run-initialize-workflow.ts:76-80`) | Proposed | Which version, if any |
| F-5 | S8:17-400, 407-432; S15:1230-1560 | `f16_record_approval_decision`; status writes from a SECURITY DEFINER function with the caller's JWT (I: subject to D11's AAL2 checks) | None | Obj absent. Application code calls it (`src/lib/workflow/record-approval-decision.ts:49`) | Proposed | Port or redesign, compatible with G-1 |
| F-6 | S9:21-118 | `f16_is_admin`; `profiles` and split `user_roles` policies | Baseline S1:117-137 live (B-9) | Obj: not applied (section 3.5) | Proposed ("Retire or redesign") | Retire or redesign |
| F-7 | S10:17-84 | `financial_requests` and attachment policy variants | Baseline S1:139-162 live (B-10, A-1) | Obj: not applied; overlaps A-2 | Proposed ("Retire or redesign") | Same |
| W5-1 | S15:189-214, 283-704 | Initialization helper (first version), state table, claim (394-527) and completion (529-704) | None | Obj absent. Application code calls both RPCs (`src/lib/workflow/initialize-workflow.ts:165,250`) | Proposed ("Port or redesign"; range corrected in section 9.4) | Port or redesign; OD-2 alignment |
| W5-2 | S15:216-268 | Workflow-field guard trusting `app.f19_*` session settings | None | Obj absent | Proposed ("Redesign"); U7 direction recorded | Replacement trust mechanism |
| W6-1 | S15:710-1093; S16:49-391 | Amendments table and `f19_amend_request_workflow` (two versions) | None | Obj absent | Proposed ("Redesign"); U9 open | OD-2 (b) design |
| F19-x | S15:9-179 | `workflow_revision` columns, data update (15-17), queue allowlist, preflight that raises (39-79), stage constraints, stage-history guard | None | Obj: stage table absent; `financial_requests.workflow_revision` not inspected → **Unknown** | Unresolved | Needed only if F-1, G-1's stage rule or W6 is adopted |

### 9.13 Validation and metadata: F22 and F4

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| V-1 | S3:14-56 | Normalization function and trigger | None | Obj absent | Proposed (alternatives: port, redesign or leave unapplied) | Choose one |
| V-2 | S3:60-97 | Twelve `NOT VALID` CHECK constraints | None | Obj: **Unknown** (not inspected) | Proposed (same row) | Choose; data validity on hosted |
| V-3 | S6:21-183 | Metadata enforce and sync functions and triggers; `financial_requests_metadata_valid` CHECK; revokes | None | Obj: functions absent; CHECK **Unknown** | Proposed (same row); U14 direction recorded | Choose; interaction with F20 (S20 header) |

### 9.14 F24 (out of scope)

| ID | Source and lines | Behaviour | Drizzle counterpart | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|---|
| X24-1 | S21:17-411 | Assignment tables, triggers and administrator RPC | None | Obj absent | Proposed ("Leave unapplied") | Confirm out of scope |
| X24-2 | S22:11-142 | Renames `f16_record_approval_decision` and recreates it as a wrapper | None | Obj absent; not mechanically repeatable | **Conflicting proposals** (F16 row versus F24 row) | Assign to one disposition |
| X24-3 | S23:20-598 | Notification tables, processor and cron job (574-598) | None | Obj absent. (R) Application code reads `f24_notifications` (`src/lib/f24-notifications-data.ts:36,110`) | Proposed ("Leave unapplied") | Confirm; how the application read is treated |
| X24-4 | S24:14-345 | `CREATE EXTENSION IF NOT EXISTS pg_net` (14), email outbox, cron job (327-345) | None | Obj absent | Proposed ("Leave unapplied") | Confirm |

### 9.15 Drizzle-only features

| ID | Source and lines | Behaviour | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|
| N-1 | D1:1-45; D2:1-4 | F11 requester status notifications | Hist: recorded. Obj: table and trigger present; function hash not supplied | Proposed ("Retain, pending hash check"); U8 direction recorded | Confirm after the hash check |
| N-2 | D9:1-153 | F10 reviewer notifications | Hist: recorded. Obj: present; exact version not established | Proposed ("Retain, pending hash check") | Same |

### 9.16 Platform prerequisites, default ACLs and out-of-band jobs

| ID | Item | Where relied on | Evidence and limits | Status | Decision required |
|---|---|---|---|---|---|
| X-1 | `auth.uid()`, `auth.jwt()`, `auth.role()`; `storage.*`; roles `anon`, `authenticated`, `service_role`; `gen_random_uuid()` | S1; D0; D6/D7 retry gates; D10/D11 | Not in either history; not inventoried | Unresolved | Record as fresh-baseline prerequisites, with platform version |
| X-2 | Default ACLs in `public` (`postgres`, `supabase_admin`); cross-cutting, refers to P-4 | Source of the Q6 broad grants and `service_role` EXECUTE | **Unknown** | Unresolved | Record or change |
| X-3 | Extensions `pg_cron` and `pg_net`, and Vault | F56 job (section 3.10); S23, S24 | (I) `pg_cron` and `pg_net` present on hosted; Vault unknown; no Drizzle file installs them | Unresolved | Record as prerequisites |
| X-4 | `f56-recovery` cron job | `src/routes/api/public/f56-recovery.ts` | (H) Every five minutes as `postgres` via `pg_net` (section 3.10). Created outside migrations (`docs/Consolidated_Production_Deployment_Plan.md`) | Unresolved | How it is recorded and reproduced |
| X-5 | Secrets: `F56_RECOVERY_SHARED_SECRET` and the managed schedule credential | AGENTS.md F5/F6 rule | Environment configuration | Unresolved | Record in the reconstruction procedure |
| X-6 | Changes made outside migration tooling | All | Cannot be ruled out | **Unknown** | Which further read-only inventories are required, and how any residual uncertainty is treated |

### 9.17 Decision register

None of these decisions has been made. Each is **Unresolved** until the owner decides it.

| # | Decision | Entries | Depends on |
|---|---|---|---|
| 1 | Applied Drizzle files are immutable; changes only by forward migration | Section 9.2 (D0–D11) | — |
| 2 | For each of S3–S24, separately: Q-R (designation as retained historical evidence), Q-L (active directory) and Q-E (fresh-environment eligibility) | Sections 9.2, 9.3 | — |
| 3 | Narrow the over-broad section 4 rows; give S22 a single disposition | Section 9.4; X24-2 | — |
| 4 | Read-only evidence required before approval: constraints, columns, indexes, default ACLs, MAINTAIN, extensions and Vault, `cron.job`, outstanding function hashes. X-6 can be narrowed but not closed by read-only inventories; any residual uncertainty must be accepted or addressed by the owner | L-1 to L-5, K-1 to K-5, V-2, V-3, F19-x, P-4, P-5, B-8, N-1, N-2, X-2, X-3, X-6 | — |
| 5 | Status-transition and trust-anchor model, including insert-time status | G-1, G-2, G-3, B-10, F-5 | 4 |
| 6 | `workflow_events` write and provenance model, including the application's direct insert | W-1 to W-6 | 4 |
| 7 | How the authoritative audit logger, its tracked-field set, F5 recovery continuity and the implementation design satisfy the **approved** OD-2 Q1 atomicity and fail-closed requirement for protected operations. Includes how D6/D8 deferred, trapped delivery and D6:39-41 backdating are brought into conformance, and how separately classified pending evidence is handled under D186. OD-2 Q1 itself is not reopened, and it does not by itself decide non-protected events | L-2 to L-6 | 4, 6 |
| 8 | F16, W5 and W6 scope, and interim handling of application call sites that reach absent objects | F-1 to F-7, W5-1, W5-2, W6-1, F19-x | 5 |
| 9 | Linking under LD-1 | K-1 to K-8 | 4, 7 |
| 10 | Privilege and integrity hardening for baseline tables, default ACLs, role-management AAL | P-1 to P-5, A-3, B-7, B-9, X-2 | 4 |
| 11 | F20: predecessor state, re-verification, port and deployment authorizations, open U-items. Re-verification uses a predecessor modelled on P-H; it does not depend on the finalized P-F (decision 13) | A-1 to A-5 | 3, 10 |
| 12 | Validation and metadata (F22 and F4) | V-1 to V-3 | 4 |
| 13 | **Downstream: fresh-environment baseline composition and record.** Already fixed by owner decisions: S1 as the canonical historical definition, and S2's exclusion. Still to determine: which, if any, of S3–S24 are eligible to execute; the Drizzle journal as it then stands; platform prerequisites, extensions, default ACLs, the F56 job and secrets. Can be finalized only after its dependencies | B-3, B-8, X-1 to X-5 | 1, 2 (Q-E for each of S3–S24), 4, 5, 6, 7, 8, 9, 10, 11, 12, 15 |
| 14 | Confirmations and no-ops | B-4, B-5, B-6, N-1, N-2, L-7 | 4 |
| 15 | F24 scope and the application's `f24_notifications` read | X24-1 to X24-4 | 3 |
| 16 | Data aspects only: existing links, half-pairs, queue rows, audit records | K-9; data aspects of L-6 | 7, 9 |

### 9.18 Not verifiable from repository evidence

- Whether every file in the 2026-12-03 run applied without error; the repository records only the baseline used.
- Every "fails" and "would execute" entry in section 9.3. These are inferences about P-H; no file was executed.
- Whether hosted has any F22, F4 or F6 constraint names (S3, S5 and S6 remain **Unknown**).
- Whether Vault exists on hosted (S24).
- Whether any tooling treats `supabase/migrations` as pending (Q-L).
- Whether P-F would reproduce P-H.
- Whether SQL was ever run on hosted outside migration tooling (X-6).
- Whether `runInitializeWorkflow` and its direct `workflow_events` insert are reached at run time.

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

## Appendix: behaviour-level disposition register

1. **Added section 9.** A behaviour-level register refining section 4. It covers:
   - file labels, status values and the assessed hosted-baseline model (P-H);
   - three separate questions for S3–S24: retention as evidence, directory location and fresh-environment eligibility;
   - an executability classification that separates mechanical repeatability from semantic effect;
   - scope corrections to over-broad section 4 rows, including the F16/F24 overlap at S22 and the W5 range;
   - per-behaviour entries with exact SQL line ranges, each statement assigned to one entry;
   - a prioritized decision register, in which the fresh-environment baseline composition is downstream (decision 13).
2. **OD-2 Q1.** Cited unchanged as owner-approved. Decision 7 concerns how the logger, tracked fields, recovery continuity and implementation design satisfy it; Q1 is not reopened or extended.
3. **Cross-references.** Added pointers from the status line, section 4, section 6, section 7 step 2 and section 8 to section 9.
4. **Unchanged.** The section 6.1 owner decisions are quoted verbatim and not expanded. Every section 9 status other than the two owner-confirmed baseline decisions and the cited approved decisions is a proposal, an open question or an evidence gap. The migration histories remain unreconciled. Nothing is authorized.
