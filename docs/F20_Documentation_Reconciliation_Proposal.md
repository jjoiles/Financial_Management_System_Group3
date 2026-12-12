# F20 Documentation Reconciliation Proposal

**Status:** Approved and applied; the documentation reconciliation stage is complete (see "Outcome" below). Revision 2 records the project owner's review conditions and approvals (section 6). The approvals cover documentation wording only. F20 implementation is not authorized and has not started.
**Targets:** `docs/F20_Audit_Event_Inventory.md` (INV) and `docs/F20_Audit_Data_Classification.md` (CLS). Both were changed only by the approved corrections (see "Outcome" below).
**Basis:** current documentation baseline `origin/main` at `39df99b88aa858df5c3a658fbd86cdcca486887d`, read with `git show`. Historical baseline: commit `c00dbc1`, which the documents described before reconciliation (approval A1).
**Prepared:** 2026-12-03. **Revision 2:** 2026-12-03. **Revision 3 (A3 revalidation):** 2026-12-03.

**Outcome (recorded 2026-12-03):**

- **Approved.** The project owner approved the reconciliation corrections in this record (sections 2 to 4 and 7.3, including the final A3 wording corrections), together with the additional consistency repairs authorized during the inventory repair pass and the classification legend correction to FU1 to FU71.
- **Applied.** The approved corrections have been applied to `docs/F20_Audit_Event_Inventory.md` (an application pass followed by an audited repair pass) and to `docs/F20_Audit_Data_Classification.md`.
- **Reviewed.** The resulting diffs of both documents were reviewed by the project owner.
- **Decision records preserved.** In the inventory, D1 to D340 and FU1 to FU71 are unchanged. In the classification document, the reproduced rows D127 to D340 are unchanged.
- **Stage complete.** The documentation reconciliation stage is complete. Open and unresolved items recorded in this proposal remain open.
- **Implementation.** F20 implementation is **not authorized** and has not started. Items C1 to C7 (section 6) still each need separate approval.
- **Line references.** Line numbers in this record refer to the documents as reviewed before the corrections were applied. They are historical and have not been renumbered.

**Revision 3 changes:**

- The A3 line-reference revalidation of both documents is complete (section 7).
- Errors found in this proposal's own earlier items are corrected in place and listed in section 7.2, including VP line numbers that earlier revisions gave incorrectly.
- New corrections A3-INV-01 to A3-INV-44 and A3-CLS-01 to A3-CLS-08 are listed in section 7.3.

**Revision 2 changes:**

- INV-01 restated: F13 and F19 changed `workflow_events` recording, permissions and provenance, while D1 to D340 remain unimplemented.
- Every `service_role` statement is requalified by evidence level (section 0.1).
- NF-12 reclassified as a gap against D288.
- NF-06 restated as an exported legacy direct-write implementation.
- Approval outcomes recorded in section 6.

## 0. How to read this proposal

Each proposed change has a category:

| Category | Meaning |
|---|---|
| **Factual** | Replaces an outdated description of current behaviour or an outdated reference. Changes no decision. |
| **Gap** | Documents an implementation gap against an existing approved decision. The decision is unchanged. |
| **Open** | Records an unresolved question. Nothing is resolved. Any new FU row needs approval first (section 6). |

**No proposed change alters an approved decision.** Specifically:

- Rows D1 to D340 and FU1 to FU70 are left untouched. New material goes into sections 2 to 7 and into section 8.4 notes.
- Decision 5 is unchanged: only trusted database functions and triggers create audit events.
- The F13/F19 verification conflict is recorded as unresolved, and no verification script is edited.
- Line numbers are those on `origin/main`. "INV:n" and "CLS:n" are lines in the current, unmodified documents.

### 0.1 Evidence levels for role privileges

Every statement in this proposal about role privileges, `service_role` above all, states which of these levels it rests on. A lower level is never presented as a higher one.

| Level | Meaning | What it can establish |
|---|---|---|
| **Explicit (migration)** | A `GRANT` or `REVOKE` in a repository migration, cited by line | What the migrations do when they are applied in order; not the effective state of any existing database |
| **Pre-existing or inherited** | Privileges that no repository migration creates, such as platform default ACLs, role membership or ownership | Nothing from repository source alone; the documents may only say that such privileges are not established here |
| **Disposable-verified** | A result recorded in a newly created disposable database, citing the record, the table and the role | That result, for that table and that database only |
| **Unverified effective** | The privilege a role actually holds in a given database | Nothing until it is checked under an authorized verification |

`BYPASSRLS` is a role attribute that exempts a role from row-level security policies. It is **not** a table privilege: a role with `BYPASSRLS` still needs `INSERT`, `UPDATE`, `DELETE` or `TRUNCATE` to perform that command. This proposal never cites `BYPASSRLS` as evidence of a table privilege.

**`service_role` on `workflow_events`, as established for revision 2:**

- **Explicit:** no repository migration grants or revokes any `service_role` privilege on `workflow_events`. A search of every file in `supabase/migrations` and `drizzle/migrations` on `origin/main` finds:
  - `service_role` grants only on `requester_status_notifications` (`drizzle/migrations/0001_f11_requester_status_notifications.sql:13`; `0002_f11_restrict_notification_grants.sql:4`);
  - one function-level revoke (F19G:524);
  - comments saying `service_role` is unchanged (F1941:42; F20A:34, 124).
- **Pre-existing or inherited:** whatever privileges `service_role` has on `workflow_events` come from outside the repository migrations. They are not established here.
- **Disposable-verified:**
  - PLAN §10 records `service_role` holding all privileges on `request_attachments`, not `workflow_events`, in a disposable database.
  - `verification/f20_attachment_authorization.sql:583-586` (T26) characterizes the `service_role` `BYPASSRLS` attribute. That is a role attribute, not a `workflow_events` privilege.
  - No disposable result for `service_role` table privileges on `workflow_events` was found.
- **Other statements:** `verification/f19_5_6/evidence/F19_5_4_historical_workflow_and_security_audit.md:82` states that "`service_role` (BYPASSRLS) ... can remove events". Its basis was not re-examined for this proposal.
- **Unverified effective:** whether `service_role` holds INSERT, UPDATE, DELETE or TRUNCATE on `workflow_events` in any database.

Abbreviations for `origin/main` files:

| Key | File |
|---|---|
| F5 | `supabase/migrations/20261015130000_f5_automated_data_logging.sql` |
| F6 | `supabase/migrations/20261015140000_f6_automated_record_linking.sql` |
| F13R | `supabase/migrations/20261115190000_f13_audit_event_recording.sql` |
| F13P | `supabase/migrations/20261115200000_f13_audit_permissions.sql` |
| F13H | `supabase/migrations/20261115210000_f13_audit_policy_helper_fix.sql` |
| F16S | `supabase/migrations/20261113160000_f16_sla_stage_tracking.sql` |
| F16R | `supabase/migrations/20261114011621_f16_fix_role_read_policies.sql` |
| F19I | `supabase/migrations/20261119030549_f19_2_workflow_integrity.sql` |
| F19G | `supabase/migrations/20261119072711_f19_2_decision_status_guard.sql` |
| F1941 | `supabase/migrations/20261119120100_f19_5_4_1_security_hardening.sql` |
| F1942 | `supabase/migrations/20261119130000_f19_5_4_2_event_provenance.sql` |
| F20A | `supabase/migrations/20261202120000_f20_attachment_authorization.sql` |
| VP | `verification/f19_5_4_2_event_provenance.sql` |
| F13T | `supabase/tests/f13_audit_logging.test.sql` |
| PLAN | `docs/F20_Attachment_Authorization_Implementation_Plan.md` |

## 1. What changed between the documentation baseline and `origin/main`

| Area | Change since `c00dbc1` | Evidence |
|---|---|---|
| Migrations | Exactly four were added: F13R, F13P, F13H and F20A | `git diff --stat c00dbc1 origin/main -- supabase/migrations` |
| Database tests | F13T added | same diff |
| Verification | Added `verification/f20_attachment_authorization.sql`, `verification/f20_attachment_authorization_disposable_db.sh`, `verification/f20_attachment_existing_record_assessment.sql` and `verification/f5-f6-f22-db-verification.sql`. VP changed by one fixture line (`:331`) | same diff |
| Source | 17 `src/` files cited by the documents changed. `src/services/request-submission.ts` and `src/hooks/useSubmitRequest.ts` no longer exist. `src/lib/workflow/run-initialize-workflow.ts` was added (commit `4222f56`, 2026-11-23) | `git diff c00dbc1 origin/main` per file |
| Merges | F13 merged through PR #171 and F19 through PR #349; the prototype fallback was removed through PR #173 (`833acd1`) | `git log origin/main --merges` |

None of the F19 commits (`481fb8a`, `a6b2a01`, `6e92dc9`) contains the F13 permissions commit `8fcba8d`. This explains why the F19 comments describe a state that no longer exists on main.

## 2. Proposed changes: `F20_Audit_Event_Inventory.md`

### INV-01 Header (INV:5-6)

- **Outdated:** "No F20 change is implemented." and "Repository basis: branch `feature/f20-immutable-audit-logs`, commit `c00dbc1` (F19 branch, not yet merged into `main`)".
- **Proposed:**
  - "F13 and F19 migrations on `main` have changed how `workflow_events` are recorded, who may write them and how their provenance is marked:
    - F13 redefined W1 (F13R:27-166);
    - F13 removed the client INSERT policies and revoked client write privileges (F13P:29-48);
    - F13 replaced the read policy (F13H:5-19);
    - F19 added the W4 to W6 workflow writers and guards (F19I, F19G);
    - F19 added the provenance guard (F1942:69-148)."
  - "The approved F20 immutable-audit architecture (D1 to D340) is not implemented. That includes append-only protection, per-request chains and hashes, external checkpoints, operation identity, actor classification, controlled provenance, metadata allowlists and the trusted writing mechanism."
  - "The separate F20 attachment-authorization remediation (`20261202120000_f20_attachment_authorization.sql`) is implemented on `main` and documented in `docs/F20_Attachment_Authorization_*`. It changes `request_attachments` and Storage access, not `workflow_events`."
  - "Current documentation baseline: `origin/main` at `39df99b`. Historical baseline: `c00dbc1`. Statements that still describe only `c00dbc1` say so explicitly."
- **Evidence:** F13R:27-166; F13P:29-48; F13H:5-19; F1942:69-148; F20A:1-38; section 1 above.
- **Category:** Factual. Baseline approved (A1).

### INV-02 §2.1 Columns, `created_at` row (INV:47)

- **Outdated:** "forced to `now()` only for client inserts (section 5.3)".
- **Proposed:** add "On `main`, no repository migration leaves INSERT with `anon` or `authenticated` (explicit revoke, F13P:44-48). Whether any other non-owner role, including `service_role`, holds INSERT in a given database is unverified (section 2.4)."
- **Evidence:** F13P:44-48; F1942:136; section 0.1.
- **Category:** Factual.

### INV-03 §2.4 Row-level security and grants (INV:72-93): replace the section body

- **Outdated:**
  - three policies "all recreated in" F16, including the two INSERT policies;
  - `anon` "SELECT only";
  - `authenticated` "SELECT, INSERT".
- **Proposed current state:**

| Item | On `origin/main` | Evidence level (section 0.1) | Evidence |
|---|---|---|---|
| SELECT policy | "Authorized users can view permitted audit history", `USING (public.f16_can_view_approval_stage(request_id))` | Explicit (migration) | F13H:5-19 |
| Helper | `f16_can_view_approval_stage`: the caller owns the request, or holds `admin`, `reviewer` or `leadership` in `user_roles` for `auth.uid()`. Same population as before; D15 is preserved | Explicit (migration) | F16S:134-173 |
| INSERT policies | Both dropped; no INSERT policy exists | Explicit (migration) | F13P:29-34 |
| Earlier SELECT policy | Dropped | Explicit (migration) | F13P:10-11 |
| `anon` | All privileges revoked; no later migration grants any | Explicit (migration); effective state unverified | F13P:44-45 |
| `authenticated` | All privileges revoked, then SELECT granted; no later migration grants INSERT, UPDATE, DELETE or TRUNCATE | Explicit (migration); effective state unverified | F13P:44-48; F1941:143 (redundant UPDATE/DELETE revoke) |
| `service_role` | No migration grants or revokes any privilege on this table. Any privileges it holds come from outside the repository migrations and are not established here. No disposable result for this table was found. Its `BYPASSRLS` attribute (characterized in T26) exempts it from RLS but grants no table privilege | Pre-existing or inherited (not established); effective privileges **unverified** | section 0.1 |
| Owner | Ownership rights, including disabling triggers. Which role owns the table, and whether the SECURITY DEFINER writers are owned by the same role, is not established from source and is **unverified** | Ownership (not a grant); runtime | table ownership; F1942:93-102 relies on it |

- **Also record:**
  - F1941:33-38 and F1942:25-29, 43-44 state that `authenticated` keeps INSERT through the owner and reviewer policies. These comments were written on a branch without F13 and **do not describe the migrations on `main`**.
  - When every migration on `main` is applied in order, the `anon` and `authenticated` result does not depend on the order F13 and F19 were applied in, because F19 only revokes on this table.
  - The effective privileges of every role in any hosted or existing database are **unverified**.
- **Category:** Factual. All effective privileges unverified.

### INV-04 §3 Writer table (INV:99-108)

| Row | Outdated | Proposed | Evidence |
|---|---|---|---|
| W1 | latest definition `f5_automated_data_logging.sql:40` | `20261115190000_f13_audit_event_recording.sql:27-166`, replacing F5:40-116; `f5_tracked_fields()` at F13R:5-25; trigger unchanged at F5:118-121 | F13R; F5:40-121 |
| W4 | `RequestDetailDialog.tsx:84` | `:83` | `src/components/RequestDetailDialog.tsx:83` |
| W5 | `initialize-workflow.ts:249` | `:250` | `src/lib/workflow/initialize-workflow.ts:250` |
| W6 | "it is called only by verification SQL" | "called only by verification SQL and the static test `src/lib/workflow/decision-status-guard-migration.test.ts`" (consistent with INV §3.11) | `git grep f19_amend_request_workflow origin/main -- src` |

**Category:** Factual.

### INV-05 §3.1 W1 (INV:110-123): describe F13R as current

- **Outdated:**
  - F5 line references (`:47`, `:54-66`, `:73-88`, `:28-38`, `:93-101`, `:106-110`);
  - the F13 "Basis note", which is phrased conditionally ("Where the F13 audit migration ... is applied").
- **Proposed:** fold the basis note into the current description.
  - Actor: F13R:34.
  - `actorRoles` snapshot: built at F13R:41-49 and written into every W1 event at F13R:67, 90, 112, 158. It is `[]` when the actor is NULL (initialized at F13R:35 and populated only for a non-NULL actor).
  - `request_created` message: F13R:59-64. Metadata: F13R:65-73.
  - `status_changed`: F13R:79-95.
  - `routing_changed`: F13R:97-117.
  - Tracked fields add `user_id` and `request_number`: F13R:22-23.
  - Value loop: F13R:122-139. `description` reduced to `{changed: true}`: F13R:124-128.
  - Message: F13R:149-155. Metadata: F13R:156-160.
  - `SET search_path = public`: F13R:31.
- **Category:** Factual. The `actorRoles` gap is NF-03.

### INV-06 §3.2 W2 (INV:125-134)

- **Outdated:** "only inserts exist (`src/lib/requests/browser-submission.ts:33`, `src/services/request-submission.ts:144`)". The second file does not exist on `main`.
- **Proposed:**
  - Remove the second reference.
  - Add the authorization now enforced by F20A:
    - INSERT only by the uploader, on the caller's own request, with path `{caller}/{request}/{file}` (F20A:59-75);
    - DELETE only by the uploader while the parent request is visible, with no administrator branch (F20A:101-112);
    - no UPDATE policy (F20A:114);
    - privileges narrowed. F20A revokes UPDATE, TRUNCATE, TRIGGER, REFERENCES and MAINTAIN from `authenticated`, and every privilege from `anon` (explicit, F20A:126-141). F20A grants nothing (comment at F20A:121-124). `authenticated`'s remaining SELECT, INSERT and DELETE are therefore pre-existing, observed only in a disposable database for `request_attachments` (PLAN §10); effective privileges elsewhere are unverified.
- **Category:** Factual.

### INV-07 §3.7 W1 inventory table (INV:207-220)

- **Outdated:** evidence cells cite F5 lines (`:40-117`, `:47`, `:60`, `:77`, `:87`, `:110`, `:53-113`, `:59-66`, `:93-110`, `:72`, `:81`, `:93-105`).
- **Proposed:**

| Item | Proposed evidence |
|---|---|
| 1 | F13R:27-166 (trigger F5:118-121) |
| 9 | name the file explicitly: `20261015130000_f5_automated_data_logging.sql:118-121`. Once item 1 points to F13R, the bare `:119-121` would otherwise resolve to F13R:119-121, which is the `old_json`/`new_json` assignments |
| 4 | F13R:34 |
| 5 | F13R:66, 89, 111, 157 |
| 6-7 | F13R:51-162 |
| 8 | F13R:65-73, 88-93, 110-115, 122-160, and add `actorRoles` (F13R:41-49) to the metadata keys |
| 10 | F13R:79, 97, 122-141 |

- **Category:** Factual.

### INV-08 §3.7 W2 inventory table (INV:224-237)

- **Outdated:** row 2, "the RLS policy lets the attachment owner or an admin delete through the API ... base migration `:159-161`".
- **Proposed:** "the uploader may delete while the parent request is visible; there is no administrator branch (F20A:101-112). Administrator deletion of other users' attachments is unresolved (attachment decision record, U-3)."
  - Update the src references: `submission-service.ts:172-179` → `:170-177`; `:154-189` → `:151-196`; `:180-188` → `:178-186`; `:161-188` → `:159-186`.
- **Category:** Factual. U-3 is recorded as Open and not resolved.

### INV-09 §3.8 Operation-to-event mapping (INV:312-326)

| Row | Outdated | Proposed | Evidence | Category |
|---|---|---|---|---|
| Prototype fallback after a failed insert | `submission-service.ts:141-149`; `browser-submission.ts:35-71`; "saved only in browser local storage" | "No prototype fallback on `main`. A request that does not reach the database returns an error ('No local fallback', `submission-service.ts:140`); removed by PR #173." Keep the D212, D276 and D321 references | `src/lib/requests/submission-service.ts:131-149`; `src/lib/requests/browser-submission.ts:1-48` | Factual. Prototype-mode retention stays Open (FU63, D321(6)); see NF-08 |
| Attachment removal through the API | "RLS allows the owner or an admin" | "the uploader only, while the parent request is visible" | F20A:101-112 | Factual |
| Request insert | `submission-service.ts:131` | `:130` | `src/lib/requests/submission-service.ts:130` | Factual |
| Attachment link | `submission-service.ts:154-189` | `:151-196` | same file | Factual |
| Workflow initialization | `initialize-workflow.ts:77-304` | `:78-305` | `src/lib/workflow/initialize-workflow.ts:78-305` | Factual |
| Whole submission | `submission-service.ts:70-258` | `:70-251` | same file | Factual |

### INV-10 §3.9 Findings (INV:330-340)

- **Outdated src references:**

| Old | New |
|---|---|
| `submission-service.ts:131-227` | `:130-222` |
| `initialize-workflow.ts:150-249` | `:151-250` |
| `submission-service.ts:161-227` | `:159-222` |
| `initialize-workflow.ts:197` (`idempotencyKey`) | `:198` |
| `:263` (key stored in metadata) | `src/lib/workflow/initialize-workflow.ts:264`, with the file named explicitly. The bare `:263` follows `power-automate.ts:181` and would otherwise resolve to `power-automate.ts` |

- **Proposed:** apply these. Unchanged: `submission-service.ts:45-67`, `:54-58` and `:86`; `browser-submission.ts:20-28`; `power-automate.ts:181`.
- **Category:** Factual.

### INV-11 §3.10 Attachment operation observations (INV:342-354)

| Location | Outdated | Proposed | Evidence | Category |
|---|---|---|---|---|
| Preamble | "Table privileges on `request_attachments` and `storage.objects` were not established beyond the RLS policies cited: **needs runtime testing**" | "Privileges on `request_attachments` are narrowed by F20A:126-141: UPDATE, TRUNCATE, TRIGGER, REFERENCES and MAINTAIN are revoked from `authenticated`, and every privilege from `anon` (explicit). F20A grants nothing to any role, `service_role` included (F20A:121-124). In a disposable database (PostgreSQL 17.11) the F20 attachment record observed: `anon` none; `authenticated` SELECT, INSERT, DELETE; `service_role` all (PLAN §10). That is disposable-verified for `request_attachments` only and says nothing about `workflow_events`. Effective privileges in any hosted or existing database are unverified. `storage.objects` table privileges remain not established." | F20A:124-141; PLAN §10 | Factual |
| Removal while retained | owner-or-admin row policy (F16 `:74-84`); owner-or-admin storage delete (base `:218-223`) | row DELETE by uploader only (F20A:101-112); storage DELETE by uploader only (F20A:199-215) | F20A | Factual |
| Replacement | "the storage UPDATE policy lets the owner change their own object (base migration `:207-216`)" | "the storage UPDATE policy is dropped and none is created; objects cannot be replaced in place (F20A:156-157, 217-219; plan G3)" | F20A:156-157, 217-219 | Factual |
| Addition | `submission-service.ts:154-189` | `:151-196` | src | Factual |
| Failed upload | `:161-170` | `:159-168` | src | Factual |
| Note below table | `:172-188` | `:170-186` | src | Factual |

### INV-12 §3.11 Actor-origin evidence (INV:357-368)

| Location | Outdated | Proposed | Category |
|---|---|---|---|
| W1 row | `browser-submission.ts:13-19`; "older `src/services/request-submission.ts:90`" | `:12-16`; remove the "older" reference (file removed) | Factual |
| W2 row | "older `src/services/request-submission.ts:144`" | remove | Factual |
| W4 row | `RequestDetailDialog.tsx:84` | `:83` | Factual |
| W5 row | `browser-submission.ts:72-80`; "older `src/services/request-submission.ts:187`"; `initialize-workflow.ts:164`, `:196`, `:249`, `:306-318` | `browser-submission.ts:35-43`; remove the "older" reference; `initialize-workflow.ts:165` (claim), `:213-217` (the `postToFlow` call; `:197` is `buildFlowPayload`), `:250` (completion), `:307-319` (server function) | Factual |
| Entry-points sentence | lists searched entry points | add that `src/lib/workflow/run-initialize-workflow.ts` is an exported legacy direct-write implementation. No production importer was identified in the inspected `src/` files, and its retirement remains outstanding under D339 (NF-06). Also add that `supabase/tests/f13_audit_logging.test.sql` exists (a test, not an entry point) | Factual; Gap via NF-06 |

### INV-13 §4.2.5 Gap table (INV:756-797): references and S26

| Row | Outdated | Proposed | Category |
|---|---|---|---|
| S2, S3 | `:93-110` (F5) | F13R:122-160. S3 also: values of `user_id` and `request_number` (F13R:22-23, 130-136) | Factual; S3's gap is wider, still under D248 |
| S4 | `:56-66` | F13R:59-73 | Factual |
| S7 | `initialize-workflow.ts:249-265` | `:250-267` | Factual |
| S10 | `:47` | F13R:34 | Factual |
| S14 | `initialize-workflow.ts:228-237` | `:229-238` | Factual |
| S20, S27, S34 | `initialize-workflow.ts:150-161` | `:151-163` | Factual |
| S21 | evidence | add F13P:29-48 (no client INSERT for `authenticated`) | Factual |
| S22 | `:96-97` | F13R:124-128 | Factual |
| S26 | "non-reserved client event types can still be inserted" (G1 client path) | "Migrations revoke INSERT from `authenticated` and drop its policies (F13P:29-48). F20.1.3 also requires removing any `service_role` client path. No migration does so, and whether `service_role` holds INSERT on `workflow_events` is unverified (section 0.1). If a non-owner role does hold INSERT, the guard rejects reserved types and marks other events `source: client` (F1942:104-137). Remains an Impl. gap under decision 5 and D199(5)" | Gap; decision 5 unchanged |
| S29 | `f5_automated_data_logging.sql:92-110` | F13R:122-160 | Factual |
| S30 | `f5_automated_data_logging.sql:80-88` | F13R:97-117 | Factual |
| S31 | `:71-78` | F13R:79-95 | Factual |
| New S41 | — | Class **Open**: `actorRoles` in every W1 event (F13R:41-49, 67, 90, 112, 158). Whether a role snapshot is permitted in future events is undecided (NF-03). Not recorded as a confirmed implementation gap | Open (B2 approved as Open) |
| New S42 | — | Class **Impl. gap**: W5 accepts a caller-supplied `_mode = 'simulated'` from any authenticated claim holder and then completes initialization (EXECUTE grant to `authenticated` at F19I:696-704; mode check :553-556; completion :626-651). D337 restricts simulation to trusted configuration (NF-11). Whether `simulated` counts as completion stays open (INV:729) | Gap against D337 (B5) |
| New S43 | — | Class **Impl. gap**: the status guard permits a trusted `submitted` to `under_review` transition without checking that an approval stage of the current revision has been approved (F19G:456-472). D288 defines `under_review` as at least one approved stage. The implementation approach (guard, writer or both) is open; the requirement is not (NF-12) | Gap against D288 (B5) |

### INV-14 §4.2.6 Business operations (INV:828)

- **Outdated:** "Prototype fallback | none | none | **no event**; browser storage only | D212, D276".
- **Proposed:** "Prototype fallback | removed from the submission path on `main` (PR #173; `submission-service.ts:140`) | — | — | D212, D276, D321; prototype-mode retention open (FU63)".
- **Category:** Factual; Open item preserved.

### INV-15 §5.1 Reads (INV:861)

- **Proposed:** cite the current policy, "F13H:13-19 via `f16_can_view_approval_stage` (F16S:134-173)", in place of the reference to the F16 policy. The meaning is unchanged.
- **Category:** Factual.

### INV-16 §5.2 INSERT (INV:863-868): replace

- **Outdated:**
  - "`authenticated` can INSERT through the two policies in section 2.4";
  - "Non-reserved event types can therefore still be inserted".
- **Proposed:**
  - The migrations revoke INSERT from `authenticated` and drop both INSERT policies (F13P:29-34, 44-48; explicit). Without the privilege, an attempt would fail at PostgreSQL's privilege check before the BEFORE trigger runs (PostgreSQL semantics; **unverified at runtime**).
  - No migration grants or revokes INSERT for `service_role` on `workflow_events`. Whether it holds INSERT is **unverified** (section 0.1). Its `BYPASSRLS` attribute would exempt it from RLS but would not by itself permit an INSERT.
  - For any non-owner role that does hold INSERT, the guard rejects reserved types and forged sources and marks other events `source: client` (F1942:104-137).
  - The F1941:33-38 and F1942:25-29, 43-44 comments are stale (INV-03).
  - Decision 5 requires that no client path remain. Removing any `service_role` path is not implemented in any migration (G1, S26).
- **Category:** Factual, plus Gap (decision 5 unchanged).

### INV-17 §5.3 Provenance guard (INV:869-882)

- **Proposed:** add "On `main`, the guard's non-owner branch is reached only by a non-owner role that holds INSERT. No migration leaves INSERT with `anon` or `authenticated`. Whether `service_role` or any other role holds it in a given database is unverified. An `authenticated` insert would be refused by the missing privilege before the guard runs (PostgreSQL semantics; unverified at runtime)."
- **Category:** Factual.

### INV-18 §5.4 Hardening (INV:883-892)

- **Proposed:** add a preceding bullet: "F13 revoked all privileges on `workflow_events` from `PUBLIC`, `anon` and `authenticated` and re-granted SELECT to `authenticated` only (F13P:44-48). The F1941 revocations on `workflow_events` are therefore already in effect from F13."
  - Correct "INSERT, UPDATE and DELETE revoked from `anon`" to note that `anon` also has no SELECT (F13P:44-45).
- **Category:** Factual.

### INV-19 §5.5 Privileged roles (INV:893-905)

- **Proposed:**
  - In the `anon`, `authenticated` row, add "no INSERT (explicit revoke, F13P:44-48)".
  - Requalify the `service_role` row (INV:898). Currently it reads "yes: UPDATE, DELETE and TRUNCATE on `workflow_events`; DELETE and TRUNCATE on `financial_requests` (cascades) | privileges unchanged by F19". Proposed: "No repository migration grants or revokes these privileges for `service_role`; any it holds come from outside the migrations. Effective privileges are **unverified**. `verification/f19_5_6/evidence/F19_5_4_historical_workflow_and_security_audit.md:82` states that `service_role` can remove events; that statement's basis was not re-examined. `BYPASSRLS` exempts the role from RLS and is not a table privilege." The underlying gap (G5, D8) is unchanged.
  - The statement about `client.server.ts` still holds on `main`: `git grep` finds no importer in `src/`.
- **Category:** Factual. `service_role` effective privileges unverified.

### INV-20 §6 Gaps (INV:907-921)

| ID | Outdated | Proposed | Category |
|---|---|---|---|
| G1 | "`authenticated` through two RLS policies; `service_role` without RLS"; evidence "VP:255-296 (PASS 3) asserts this behaviour" | "The migrations remove client INSERT for `authenticated` (explicit: F13P:29-48). F20.1.3 also requires removing any `service_role` client path. No migration addresses `service_role` on `workflow_events`, and its effective INSERT privilege is unverified (section 0.1), so the decision 5 requirement is not shown to be met. VP still expects `authenticated` client events (VP:170-173, 255-298), which contradicts F13T:186-189; see G12" | Gap; decision 5 unchanged |
| New G12 | — | "Verification artifacts on `main` contradict each other on `authenticated` INSERT. Expecting it:<br>• VP:170-173 asserts the privilege;<br>• VP section 2 (:192-252) expects rejection by the guard's own messages (:221, :227);<br>• VP PASS 3 (:255-298) expects requester, reviewer and admin client events to succeed;<br>• `verification/f19_5_4_1_security_hardening.sql:209-211` lists `authenticated` INSERT on `workflow_events` among its expected privileges;<br>• the same script expects owner and reviewer client inserts to succeed (:441-447);<br>• the runner `verification/f19_5_4_1_disposable_db.sh` applies every pre-hardening migration, F13 included (:66-71), and then seeds a client event as `authenticated` (:84-92).<br>Against that, F13T:186-189 asserts that `authenticated` cannot INSERT, which matches F13P:44-48. From source alone, the runner's seed and these expectations would be refused on `main`; this is predicted, not run. No recorded runtime result establishes that VP passes on `main`. The F20 attachment record reports T12 only as 'each F19 suite ends the same way with and without' F20A (PLAN §10), and VP was edited after F13 (`:331`) without changing these expectations. **Unresolved.** Whether VP is revised to follow F13 and decision 5 needs separate approval (D145(5), D145(8))." | Open |
| New G13 | — | "An exported legacy direct-write implementation remains in source: `src/lib/workflow/run-initialize-workflow.ts`, re-exported by `src/lib/workflow/initialize-workflow.ts:7`. No production importer was identified in the inspected `src/` files. Its retirement is an outstanding requirement under D339 (NF-06)" | Gap (B1 approved) |

### INV-21 §7 F20.1 mapping (INV:929-933)

| Row | Column | Proposed | Category |
|---|---|---|---|
| F20.1.3 | Current | prepend: "`authenticated` INSERT privilege and policies removed by F13 (explicit, F13P:29-48). No migration addresses `service_role`; its effective privileges are unverified." Keep the provenance-guard text. Do not change the requirement column | Factual |
| F20.1.5 | Current | add F13T and `verification/f20_attachment_authorization.sql` with its runner as existing artifacts | Factual |

### INV-22 §7.1 Verification artifacts (INV:937-950)

| Artifact | Proposed entry | Category |
|---|---|---|
| VP PASS 1 (`:170-173`), section 2 (`:192-252`) and PASS 3 (`:255-298`) | "Already inconsistent with F13 on `main`; see G12. Unresolved; not edited." | Open |
| `verification/f19_5_4_1_security_hardening.sql` (`:202-217`, `:441-447`) and runner seed `verification/f19_5_4_1_disposable_db.sh` (`:84-92`) | "Encode pre-F13 expectations: `anon` SELECT, `authenticated` INSERT and SELECT, and full `service_role` privileges on `workflow_events`, plus client inserts that succeed. Already inconsistent with F13 on `main`. The `service_role` row is a script expectation, not a recorded result. See G12. Unresolved; not edited." | Open |
| F13T (`:181-209`) | "Asserts `authenticated` SELECT only and no `anon` SELECT on `workflow_events`. Consistent with decision 5. Affected if F20.1 changes grants or adds columns." | Factual |
| `verification/f20_attachment_authorization.sql` (`:408-409`) and T11 | "Asserts `authenticated` cannot UPDATE or DELETE `workflow_events`. T11 compares hashes of `workflow_events` rows (PLAN T11), so adding a column affects it in the same way as the F19 runner." | Factual |
| `verification/f20_attachment_authorization_disposable_db.sh` | "Compares `workflow_events` policies, triggers and grants with and without F20A (PLAN §10, T12). Affected by any F20.1 change to them." | Factual |

### INV-23 §8.4 note on D277(6) (INV:1397)

- **Outdated:** "Where the F13 audit migration ... is applied".
- **Proposed:** "On `main` the F13 audit migration is present (F13R:22-23, 130-136): W1 records `user_id` and `request_number` changes ..." Keep the rest of the note. **D277 text unchanged.**
- **Category:** Factual.

### INV-24 §8.4: new notes (no decision text changed)

- **INV-24a:** a note summarising INV-03, INV-16 and G12. "Decision 5 and F20.1.3 are unchanged; the F13/F19 verification conflict is unresolved."
- **INV-24b:** a note for NF-05, worded as an open question with no new FU number (B4).
- **INV-24c:** a note recording NF-11 as an implementation gap against D337 (S42) and NF-12 as an implementation gap against D288 (S43). The note says that D337 and D288 are unchanged, and that only the implementation approach is open.
- **Category:** INV-24a and INV-24b Open; INV-24c Gap.

### INV-25 Line-reference revalidation (whole document)

- 17 cited `src/` files changed after `c00dbc1`. The tables above cover the references I checked.
- **Proposed:** before applying, re-verify every remaining `src/` reference against `main`, especially those in §3.7 W3 to W6 and the §4.2.4 per-event tables.
  - Also re-verify the migration and verification-file references in both documents, including those this proposal supplies.
- **Status:** required by A3 before either document is edited. **Performed in revision 3** (section 7).
- **Category:** Factual.

## 3. Proposed changes: `F20_Audit_Data_Classification.md`

### CLS-01 Header (CLS:5-6)

- **Proposed:** same basis change as INV-01. The existing status sentence ("No minimization, validation, retention or access change is implemented") remains accurate.
- **Category:** Factual. Needs approval A1.

### CLS-02 §1 Scope (CLS:23)

- **No change proposed.** `request_workflow_amendments` stays out of scope as already decided.
- My earlier review mentioned that table. It is recorded here only so the scope decision is not reopened.

### CLS-03 §2.2 Classification matrix (CLS:42-78)

- **Proposed:** add two rows. B3 approves adding them. Each row carries the label "**Classification proposed; not approved.**" in the document:
  - **`metadata.actorRoles`.** Every W1 event; the actor's role names at event time (F13R:41-49). Suggested category: personal (it is linked to the pseudonymous actor UUID) and security-relevant.
  - **`request_updated.changes.user_id` and `.request_number`.** Previous and new values (F13R:22-23, 130-136). `user_id` values are pseudonymous personal data, matching the existing actor-UUID treatment.
- **Category:** Open. The rows are approved for addition (B3); the classifications are not approved.

### CLS-04 §3.1 Application reader (CLS:466-473)

| Outdated | Proposed | Evidence | Category |
|---|---|---|---|
| "Fetched (`:31-34`)" | `:35-39` | `src/lib/activity-data.ts:35-39` | Factual |
| "Displayed: ... renders `message`, `created_at` and `event_type` only. `actor_user_id` and `metadata` are fetched but not displayed." | "Renders `message`, `event_type`, `created_at` and an actor label. The label is the actor's `profiles.display_name`, otherwise `User (<first 8 characters of the UUID>)`, and **'System' when `actor_user_id` is NULL**. `metadata` is not displayed." | `src/lib/activity-data.ts:52-93`; `src/components/RequestDetailDialog.tsx:428-470` (`:461`) | Factual; see NF-05 |
| (new) | "Actor names come from `profiles`. A requester can read only their own profile, so staff actors appear to requesters as UUID prefixes; staff see display names." | F16R:57-64 | Factual |
| `RequestDetailDialog.tsx:435-472` | `:428-470` | src | Factual |
| "not rendered for local prototype rows (`RequestDetailDialog.tsx:405`)" | remove. There is no prototype check in `ActivityLog` on `main`; line 405 is `DetailRow` | `src/components/RequestDetailDialog.tsx:398, 405, 428-470` | Factual |
| routes `requests.tsx:147`, `tracking.tsx:191` | `requests.tsx:203`, `tracking.tsx:187` (`index.tsx:205` unchanged) | src | Factual |

### CLS-05 §3.2 Who can read events (CLS:475-489)

- **Proposed:**
  - Reference the F13H policy (INV-03).
  - Change the `anon` row to "none: no policy and no privilege (F13P:44-45)".
  - Requester row: add "and sees actor display labels as described in section 3.1".
  - `rbac.ts:32-34` is unchanged on `main`.
- **Category:** Factual.

### CLS-06 §3.4 `request_updated` values (CLS:503-509)

- **Proposed:**
  - Replace `f5_automated_data_logging.sql:28-38, 93-101` with F13R:5-25, 122-139.
  - Fold the F13 basis note into the current text (`user_id`, `request_number`, `actorRoles`).
  - The D9 and D16 text and FU24, FU27 and FU29 are unchanged.
- **Category:** Factual, plus Gap (D16, D248 unchanged).

### CLS-07 §3.5 Free text (CLS:517-531)

- **Outdated:** "Client events | none | all columns | **yes** (message)".
- **Proposed:** "Client events | none | all columns | yes (message). The migrations revoke INSERT from `authenticated` (explicit, F13P:44-48). Whether `service_role` holds INSERT is unverified. Any non-owner insert that does occur is normalized to `source: client` (F1942:113-137)". The direction "the client INSERT path is removed (decision 5)" is unchanged.
- **Category:** Factual, plus Gap.

### CLS-08 §4 Privacy gaps table (CLS:536-550)

- **Proposed:** add a row, "Actor labels in requester-facing history: display names or UUID prefixes, and 'System' for NULL actors (section 3.1; NF-05)", marked **open**. It is not marked as a gap, because whether D142, D235 and D265 govern presentation is undecided. No new FU number is assigned (B4).
- **Category:** Open (B4).

### CLS-09 §5 F20.2 mapping (CLS:582-587)

- **Proposed:** in the F20.2.4 "current" cell, cite F13H:13-19 and F16S:134-173. The population is unchanged and D15 is preserved. In the F20.2.6 row, list F13T as an existing check of read and write privileges.
- **Category:** Factual.

### CLS-10 §2.9 summary paragraph (CLS:244) and D-row copies

- **No change proposed** to any reproduced decision text, including the prototype references inside D212, D276 and D321. Those are decision text, and FU63 remains open.

## 4. New findings to add

| ID | Finding | Evidence (`origin/main`) | Category | Proposed location |
|---|---|---|---|---|
| NF-01 | F13P and F13H are not mentioned in either document. They remove `authenticated` INSERT and replace the SELECT policy | F13P:7-52; F13H:5-19 | Factual | INV §2.4, §5; CLS §3.2 |
| NF-02 | Verification artifacts contradict each other on `authenticated` INSERT, and no runtime result resolves it | VP:170-173, 192-252, 255-298; `verification/f19_5_4_1_security_hardening.sql:209-211, 441-447`; `verification/f19_5_4_1_disposable_db.sh:66-71, 84-92`; F13T:186-189; PLAN §10 (T12 differential only) | Open | INV G12, §7.1 |
| NF-03 | Every W1 event carries `actorRoles`. It is not in any approved event-specific metadata (D243, D249, D253 to D255, D259) or allowlist (D201, D224). Whether a role snapshot is permitted is undecided. D262 to D265 approve actor *classification*, not roles | F13R:41-49, 67, 90, 112, 158 | Open; not recorded as a confirmed gap (B2) | INV S41, §3.1; CLS §2.2 |
| NF-04 | W1 records previous and new `user_id` and `request_number` values. These columns are unguarded (D277) and stored as values (D248 default is indicators) | F13R:22-23, 130-136 | Gap (D248, D277 unchanged) | INV S3, S33; CLS §3.4 |
| NF-05 | The activity history labels NULL-actor events "System" and shows actor display names or UUID prefixes. D235 and D265 say NULL never implies a system identity. Whether those event-content rules, and D142's requester-facing filtering, govern this presentation is undecided | `src/lib/activity-data.ts:89-91`; `RequestDetailDialog.tsx:461` | Open; no new FU number (B4) | INV §8.4; CLS §3.1, §4 |
| NF-06 | `run-initialize-workflow.ts` is an **exported legacy direct-write implementation**. It exports `runInitializeWorkflow`, and `initialize-workflow.ts:7` re-exports it. It performs:<br>• a direct client INSERT of `workflow_initialized` or `workflow_failed` (`:251-266`);<br>• a client RPC call to `f16_start_initial_approval_stage` (`:76-80`);<br>• a direct routing UPDATE (`:158-164`);<br>• a direct `workflow_triggered_at` UPDATE (`:277-280`).<br>It also reads `workflow_events` directly (`:104-109`). In the inspected `src/` files, the only importer found is the test `initialize-workflow.test.ts:3`, which exercises it against mocked tables (`:381-497`); **no production importer was identified**. Because it is exported, a future importer could reach it. Under the migrations on `main` its event insert would be refused by the missing `authenticated` INSERT privilege (F13P:44-48) and by the guard for reserved types (F1942:104-111); neither is verified at runtime. **Retirement remains an outstanding requirement under D339**; this proposal does not perform it (C3) | `src/lib/workflow/run-initialize-workflow.ts`; `src/lib/workflow/initialize-workflow.ts:7`; `git grep` over `src/` on `origin/main` | Gap (decision 5, D309, D339 unchanged) | INV §3.11, G13 |
| NF-07 | F20 attachment authorization is implemented on `main`. It changes who reaches W2 and leaves U-3 (administrator deletion) and U-4 (database enforcement of submission timing) unresolved. In a disposable database, `service_role` was observed creating a cross-user attachment row (PLAN §10, T26; accepted residual risk); that is disposable-verified for `request_attachments` only | F20A:1-38, 59-141; PLAN §10; `verification/f20_attachment_authorization.sql:583-586` | Factual; U-3 and U-4 Open | INV §3.2, §3.7 W2, §3.10 |
| NF-08 | The submission prototype fallback is removed. Analytics and reviewer notifications still accept prototype rows, and I found no producer in `src/`. FU63 and D321(6) remain open | `submission-service.ts:140`; `efficiency-analytics.ts:43-45`; `efficiency-active-queue-workload.ts:108-133`; `reviewer-notifications.ts:30-34` | Factual; Open preserved | INV §3.8, §4.2.6 |
| NF-09 | No repository migration grants or revokes any `service_role` privilege on `workflow_events`, so whatever privileges it holds there come from outside the migrations. No disposable result exists for this table: PLAN §10 covers `request_attachments` only, and T26 characterizes the `BYPASSRLS` attribute, not table privileges. The effective privileges are **unverified**. The documents' existing statements that `service_role` can insert, update, delete or truncate events (INV §2.4, §5.2, §5.5; G1, G5) should be requalified accordingly (INV-03, INV-16, INV-19, INV-20). D8 and G5 are unchanged | search of `supabase/migrations` and `drizzle/migrations` on `origin/main` (section 0.1) | Factual; effective privileges unverified | INV §2.4, §5.2, §5.5, §6 |
| NF-10 | VP was edited on `main` after F13 (`:331`, fixture path for F20A) without its INSERT expectations changing | `git diff c00dbc1 origin/main -- VP` | Open | INV G12 |
| NF-11 | Any authenticated claim holder can pass `_mode = 'simulated'` directly to W5, which then completes initialization and starts stage 1 (`F19I:553-556`, `:626-651`). The application chooses `simulated` only when `POWER_AUTOMATE_FLOW_URL` is unset (`initialize-workflow.ts:207-211`). INV:729 leaves open "whether `simulated` mode counts as completion"; it does not record caller selection. D337 restricts simulation to trusted configuration | F19I:526, 553-556, 696; `initialize-workflow.ts:207-211` | Gap against D337 (B5); the counting question stays Open (INV:729) | INV §3.5, §4.2.4 W5, S42 |
| NF-12 | The status guard permits trusted `submitted → under_review` without checking that an approval stage of the current workflow revision has been approved (F19G:456-472). D288 already defines `under_review` as requiring at least one approved stage, so the guard's permissive behaviour is an **implementation gap against D288**, not an unresolved design decision. S37 records W6's outcome; this finding records the guard. Only the implementation approach is open: enforcement in the guard, in the trusted writers, or both | F19G:456-472 | Gap against D288 (B5); implementation approach open | INV §4.2.5 S43, near S37 |

## 5. Items that stay unchanged

- All D-series rows (D1 to D340), their "clarified by" text and the FU-series rows (FU1 to FU70).
- Decision 5 and the F20.1.3 requirement column.
- The VP file and every other verification script.
- `.gitignore`, the untracked F20 documents and `verification/debug_claim.sql`, which was not opened. (This described the proposal stage. The two target documents were later changed only by the approved corrections; see "Outcome" at the top of this record.)
- The classification document's scope decision on `request_workflow_amendments`.

## 6. Project owner review: approvals and conditions (recorded 2026-12-03)

These approvals cover documentation wording only. They authorize no implementation, verification, privilege change or code change.

**Review corrections applied in revision 2:** INV-01 restated; `service_role` statements requalified (section 0.1; INV-02, INV-03, INV-11, INV-13 S26, INV-16, INV-17, INV-19, INV-20 G1, INV-21, CLS-07, NF-07, NF-09); NF-12 reclassified as a gap against D288; NF-06 restated.

**A. Applying the proposal**

| Item | Outcome |
|---|---|
| A1 | **Approved.** `39df99b` is the current documentation baseline; `c00dbc1` is retained as the historical baseline (INV-01, CLS-01) |
| A2 | **Approved in principle**, subject to the review corrections above and to the full revalidation pass (A3) |
| A3 | **Required before either document is edited.** The full line-reference revalidation (INV-25) was **performed in revision 3** (section 7). Its new corrections (section 7.3) were subsequently approved and applied (see "Outcome" at the top of this record) |

**B. New entries** (wording only; nothing resolved)

| Item | Outcome |
|---|---|
| B1 | **Approved:** add G12 (unresolved verification conflict) and G13 (exported legacy direct-write implementation) |
| B2 | **Approved as Open:** S41 (`actorRoles`) is recorded as Open, not as a confirmed implementation gap |
| B3 | **Approved:** add the two CLS-03 rows, each explicitly marked "Classification proposed; not approved" |
| B4 | **Approved:** record NF-05 as Open without assigning a new FU number |
| B5 | **Approved:** record NF-11 as a gap against D337 (S42) and NF-12 as a gap against D288 (S43) |

**C. Not authorized** (each still needs its own separate approval)

- **C1.** Revising `verification/f19_5_4_2_event_provenance.sql` or any other verification script. G12 stays unresolved, and no script is edited.
- **C2.** Establishing or changing `service_role` (or any role's) privileges on `workflow_events`, or on any other table (decision 5, D8).
- **C3.** Retiring or otherwise changing `run-initialize-workflow.ts`, or any other application code (D339).
- **C4.** Deciding whether role snapshots (`actorRoles`) are permitted in future events.
- **C5.** Deciding whether event-content rules on NULL actors (D235, D265) govern application presentation.
- **C6.** Deciding whether prototype mode is retained, redesigned or removed (FU63, D321(6)).
- **C7.** Running any hosted or disposable-database verification (D145(6), D236).

**Next steps, in order:**

1. ~~Perform the A3 revalidation pass.~~ Done (section 7).
2. ~~The owner reviews the section 7.2 corrections to this proposal and the section 7.3 new corrections.~~ Done: approved.
3. ~~Only after that, and on the owner's instruction, apply the approved changes to the two F20 documents.~~ Done: applied to both documents, and the resulting diffs were reviewed.
4. F20 implementation is not authorized and has not started. Items C1 to C7 above still each need separate approval.

## 7. A3 line-reference revalidation (revision 3)

### 7.1 Method and counts

**Method.** All reading was read-only, against `origin/main` at `39df99b88aa858df5c3a658fbd86cdcca486887d`, using `git show`, `git grep` with the `:!verification/debug_claim.sql` exclusion, `git log` and `git ls-tree`. The documents were read from the working tree.

- A script listed every repository reference in both documents. The document text, not the script, decided what each reference cited, including bare `:n` references that inherit their file from an earlier row.
- Six read-only reviewers each took a range of lines and checked whether each cited range supports its statement. Their ranges: INV 1-199, 200-290, 291-379, 380-759 and 760-959; INV 960-1595 together with all of CLS.
- Every finding that changes meaning (sections 7.2 and 7.3) was then re-checked directly against `origin/main` before it was recorded here.
- `verification/debug_claim.sql` is not tracked on `origin/main`. It was never opened, and the document lines that merely mention it were skipped.
- Nothing was run, written to the repository or committed.

**Counts.** Each count is the number of reference occurrences checked, including current-behaviour statements whose truth depends on source. The two documents' own cross-references were not counted.

| Document | Checked | Correct | Outdated, easy fix | Incorrect | Unverifiable from source | Runtime-dependent |
|---|---|---|---|---|---|---|
| `F20_Audit_Event_Inventory.md` | 401 | 273 | 92 | 34 | 1 | 1 |
| `F20_Audit_Data_Classification.md` | 52 | 34 | 8 | 9 | 0 | 1 |

- Most of the inventory's outdated and incorrect references were already covered by sections 2 and 3 of this proposal. The rest, together with statement-level problems that the counts above do not include, are listed in section 7.3.
- In the classification document, 12 decision rows reproduce inventory decision rows word for word, so they share the inventory's findings.

### 7.2 Corrections to this proposal's own earlier items (applied in place)

| ID | Item | Error | Correction now in the item | Evidence (`origin/main`) |
|---|---|---|---|---|
| R1 | INV-04 | W1's F5 body given as `F5:40-117`, trigger at `:119-121` | `F5:40-116`; trigger statements `F5:118-121` | F5:40-121 |
| R2 | INV-06 | Said `authenticated` "keeps" SELECT, INSERT and DELETE, which overstated what F20A establishes | F20A only revokes. The remaining privileges are pre-existing and disposable-verified only for `request_attachments` | F20A:121-141; PLAN §10 |
| R3 | INV-07 | Left W1 item 9's bare `:119-121` to resolve against F13R once item 1 moves to F13R | Item 9 names `20261015130000_f5_automated_data_logging.sql:118-121` | F5:118-121; F13R:119-121 |
| R4 | INV-10 | Bare `:264` would resolve to `power-automate.ts` | The file is named: `src/lib/workflow/initialize-workflow.ts:264` | initialize-workflow.ts:256-266 |
| R5 | INV-11 | "revoked explicitly" read as all privileges revoked | "narrowed": the revoked privileges are listed | F20A:126-141 |
| R6 | INV-12 | Mapped "posts to Power Automate" to `:197`, which is `buildFlowPayload` | `:213-217` (`postToFlow`) | initialize-workflow.ts:197, 213-217 |
| R7 | INV-13 S42 | Cited `F19I:526`, the grant on the *claim* function | `F19I:696-704`, the grant on `f19_complete_workflow_initialization` | F19I:523-527, 696-704 |
| R8 | INV-20 (G1, G12), INV-22, NF-02 | VP cited as `:159-162` (INSERT assertion), `:209-220` (section 2) and `:269-295` (PASS 3). These came from a mislabelled excerpt and were also given in my earlier review reports. `:159-165` is actually the default-ACL check | `VP:170-173`; section 2 `:192-252`, with guard-message expectations at `:221` and `:227`; PASS 3 `:255-298` | VP:144-189, 192-252, 255-298 |
| R9 | INV-22, G12, NF-02 | F13T cited as `:182-207` and `:187-188` | `:181-209`; INSERT assertion `:186-189` | F13T:181-209 |
| R10 | G12, NF-02, INV-22 | Named only VP and F13T as conflicting artifacts | Now also names `verification/f19_5_4_1_security_hardening.sql:209-211, 441-447` and the runner seed `verification/f19_5_4_1_disposable_db.sh:66-71, 84-92`. Still Open; no script edited (C1) | as cited |
| R11 | INV-03 | Owner row stated ownership without qualification | Owner identity, and writer ownership, marked unverified | F1942:93-102 |
| R12 | INV-05 | Did not say what `actorRoles` holds for a NULL actor | `[]` for a NULL actor | F13R:35, 41-49 |
| R13 | NF-06 | Omitted the legacy file's direct read of `workflow_events` and the test that exercises it | Added `run-initialize-workflow.ts:104-109` and `initialize-workflow.test.ts:381-497` | as cited |

None of R1 to R13 changes an approved decision or an approval outcome in section 6.

### 7.3 New corrections found by the revalidation

These corrections were approved by the project owner and have been applied (see "Outcome" at the top of this record). Unless marked otherwise, each correction only documents current behaviour and changes no approved decision. Where a reference sits inside a decision (D) or follow-up (FU) row, the correction is a note outside the row, and the row text is unchanged.

#### 7.3.1 `F20_Audit_Event_Inventory.md`

**Header, §2 and §3 (writer descriptions)**

| ID | Section (INV line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-INV-01 | §3 (97); §5.3 (873) | All six writers are "owned by the table owner, so their inserts ... pass the ... guard as database-generated" | Replace with: "All six writers are SECURITY DEFINER functions (source). Their function owners and the owner of `workflow_events` cannot be established from repository source. Whether that ownership satisfies the provenance guard's owner check (`current_user` equal to the table owner), and therefore whether their inserts are treated as database-generated, is unverified." | SECURITY DEFINER: F13R:30; F5:126; F6:169; F19I:539, 1238; F19G:62. Owner check: F1942:93-102 | Factual (runtime qualification) | No |
| A3-INV-02 | §3 (108); §3.11 (359) | `requireSupabaseAuth` "creates a client that runs as `authenticated`" | "creates a client that sends the caller's bearer token; the database role is the token's role claim (`authenticated` for user sessions), which is runtime behaviour" | `src/integrations/supabase/auth-middleware.ts:31-66` | Factual (runtime qualification) | No |
| A3-INV-03 | §3.1 (112); §8.4 D157 note (1492) | "the browser routing write in `initialize-workflow.ts:152`" | "the routing write in the `initializeWorkflow` server function, made with the caller's authenticated client (`initialize-workflow.ts:151-163`, server function `:307-319`)". 1492 is note text, not a D row | `src/lib/workflow/initialize-workflow.ts:151-163, 307-319` | Factual | No |
| A3-INV-04 | §3.1 (113) | The NULL-actor examples (owner, `service_role`, SQL editor) are stated as fact | Mark them as runtime-dependent and unverified | F13R:34 | Factual (runtime qualification) | No |
| A3-INV-05 | §3.3 (144) | `request_links` SELECT policy `:143-158` | `:143-156`. `:158-162` is the separate DELETE ("dismiss") policy | F6:143-156, 158-162 | Factual | No |
| A3-INV-06 | §3.4 (153) | W4's status update "fires W1, producing `status_changed` and possibly `routing_changed`" | "fires W1: `status_changed` only when the status actually changes (no event when a stage advances while already `under_review`); `routing_changed` when advancing to a new stage label" | F19I:1374-1380, 1433-1437, 1499-1507; F13R:79, 97 | Factual | No |
| A3-INV-07 | §3.5 (164) | W5 metadata merge cited as `:654-668` | `:654-673`; the metadata expression is `:665-672` | F19I:654-673 | Factual | No |
| A3-INV-08 | §3.5 (165) | "What the app sends" `initialize-workflow.ts:207-265` | `:207-267` (messages at `:207-248`; RPC metadata `:256-266`) | initialize-workflow.ts:207-267 | Factual | No |
| A3-INV-09 | §3.6 (181) | Lists the columns W6 updates | Add `workflow_triggered_at`: cleared at :249 and set at :348. It is not a W1 tracked field, so it writes no event | F19G:238-250, 345-349; F13R:5-25 | Factual | No |
| A3-INV-10 | §3.6 (183-184) | Side effects: `status_changed` "when moving from `under_review` to `submitted`"; `routing_changed` unconditional | "`status_changed`: `under_review` to `submitted` (only from `under_review`), then `submitted` to `under_review` (always); `routing_changed` only when `routed_to` changes". Consistent with INV:187; the D294 to D297 gap is unchanged | F19G:238-250, 345-349; F13R:79, 97 | Factual | No |

**§3.7 writer inventory**

| ID | Section (INV line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-INV-11 | W1 item 2 (210) | `initialize-workflow.ts:150-161`; "any direct SQL, `service_role` or owner update" | `:151-163`; "any direct owner (SQL) update, or an update by a role that holds UPDATE on `financial_requests`; whether `service_role` does is unverified (§0.1)" | initialize-workflow.ts:151-163; no `service_role` grant in any migration | Factual | No |
| A3-INV-12 | W1 item 11 (219) | `F19G:397-528` | `:397-530` (the trigger statement ends at :530) | F19G:397-530 | Factual | No |
| A3-INV-13 | W3 item 2 (244) | The guard lets "`grant_number`, `university_program`, `amount`, `department` or `funding_source`" change only through W6 | The guard covers `amount`, `funding_source`, `grant_number`, `principal_investigator` and `university_program`. It does **not** cover `department`, so a permitted update to `department` can still fire W3 after initialization | F19I:233-245; F19G:238-250; F6:249-252 | Factual. Whether `department` should be protected is **Open** and is not resolved here | No |
| A3-INV-14 | W4 items 1-2 (260-261) | `F19I:1230-1555`; `RequestDetailDialog.tsx:84` | `:1230-1560`; `:83` | F19I:1230-1560; RequestDetailDialog.tsx:83 | Factual | No |
| A3-INV-15 | W5 item 2 (278) | `submission-service.ts:204-227`; `browser-submission.ts:72-80`; `initialize-workflow.ts:77-304` | `:198-222`; `:35-43`; `:78-305` (server function `:307-319`) | as cited | Factual | No |
| A3-INV-16 | W5 item 5 (281) | "every other metadata key and the message come from the caller" | "the function also sets `mode`, `attempts` (clamped at 0 or above), `requestRevision` and `initialStageId`; all other metadata keys come from the caller; the message is the caller's or a default" | F19I:664-672 | Factual | No |
| A3-INV-17 | W5 items 6, 8, 9, 11 (282-287) | `initialize-workflow.ts:150-161`, `:249-265`, `:150-249`, `:267-276`; `submission-service.ts:222-227` | `:151-163`, `:250-267`, `:151-250`, `:269-278`; `submission-service.ts:217-222` | as cited | Factual | No |

**§3.8 to §3.11**

| ID | Section (INV line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-INV-18 | §3.8 (323, 325); §3.9 (332); §3.10 (351); §3.11 (363); §4.2.6 (830); §6 G2 (912), G5 (915); §5.5 paragraph (905) | `service_role` stated as able to delete, update or insert requests, or to bypass protections generally | Qualify each, treating the two tables separately:<br>• **`workflow_events`:** "No repository migration grants or revokes any `service_role` privilege on `workflow_events`; its effective privileges are unverified (§0.1)."<br>• **`financial_requests`:** "No repository migration grants or revokes any `service_role` privilege on `financial_requests` either; its effective INSERT, UPDATE, DELETE and TRUNCATE privileges are unverified. The only explicit migration changes to `financial_requests` privileges concern `anon` and `authenticated`: TRUNCATE, TRIGGER and REFERENCES are revoked from both (F1941:120-127), INSERT, UPDATE and DELETE from `anon` (F1941:133-140), and DELETE from `authenticated` (F1941:142). Where a non-owner role can write `financial_requests`, the F19.2 status guard still restricts status changes and inserts (F19G:409-453); that guard is a trigger, not privilege evidence."<br>• **Both:** "`BYPASSRLS` exempts a role from RLS only and grants no table privilege."<br>The `workflow_events` finding is not evidence for `financial_requests`. G2 and G5 themselves are unchanged | `workflow_events`: migration search (§0.1). `financial_requests`: same search (no `service_role` grant or revoke on that table); F1941:120-127, 133-140, 142; F19G:409-453 | Factual | No (G2, G5 and D8 unchanged; 905 is not the D340 row) |
| A3-INV-19 | §3.9 (336) | "An older implementation ... exists in `src/services/request-submission.ts:84-115`, reached through `src/hooks/useSubmitRequest.ts`" | "existed at `c00dbc1`; both files were removed on `main` (commit `30911b8`, 'Remove prototype localStorage fallback')" | `git log --diff-filter=D` → `30911b8`; absent from `ls-tree` | Factual | No |
| A3-INV-20 | §3.11 (370) | "The F19.5.4.2 guard marks every non-owner insert `source: client`" | "marks every non-owner insert **it accepts** `source: client`; it rejects reserved types, reserved sources and foreign actors. On `main` only a role holding INSERT reaches it (INV-17)" | F1942:100-137 | Factual | No |
| A3-INV-21 | §3.12 W6 table (295, 304) (optional) | "only verification SQL calls it"; RAISE range `:81-223` | "verification SQL and scripts" (`verification/f19_2_status_guard_concurrency.sh:81`); `:81-356` | as cited | Factual | No |

**§4 current event types and §4.2 specifications**

| ID | Section (INV line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-INV-22 | §4 (409); §4.2.1 (470) | "no application code in `src/` inserts into `workflow_events`"; "The only reader is `src/lib/activity-data.ts:31`" | "No production code path in `src/` inserts into `workflow_events`. The exported legacy `run-initialize-workflow.ts` contains a direct INSERT (`:251-266`) and a direct read (`:104-109`); its only importer found is a test (NF-06, G13). The production reader is `src/lib/activity-data.ts:35-39`" | run-initialize-workflow.ts:104-109, 251-266; initialize-workflow.ts:7; initialize-workflow.test.ts:3; activity-data.ts:35-39 | Factual; Gap via NF-06 | No |
| A3-INV-23 | §4.2 sources read (461, 464, 465) | W1 `F5:40-117`; reader `activity-data.ts:25-60`; RLS source is the F16 fix only | W1 F13R:27-166 (trigger F5:118-121); reader `:30-104`; add F13P:10-11, 29-34, 44-48, F13H:13-19 and F20A:50-51, 101-112 as superseding sources | as cited | Factual | No |
| A3-INV-24 | §4.2.1 tests (490-493) | `initialize-workflow.test.ts` "does not exercise W5 itself" (only completion-mode mapping) | Add: "It also imports the exported legacy `runInitializeWorkflow` and checks, against mocked tables, that it writes `workflow_initialized` or `workflow_failed` rows directly" | initialize-workflow.test.ts:3, 381-497 | Factual | No |
| A3-INV-25 | §4.2.1 (496-499) | VP PASS 3 "asserts that client events of other types are accepted" | Keep the description and add a cross-reference to G12. It conflicts with F13 on `main`. Unresolved | VP:255-298; F13P:44-48; F13T:186-189 | Open | No |
| A3-INV-26 | §4.2.1 (507) | "under G1, `authenticated` and `service_role` can still insert event types outside the reserved list" | Use the G1 wording from INV-20: `authenticated` INSERT revoked (explicit); `service_role` unverified; any accepted non-owner insert is marked `source: client` | F13P:29-48; F1942:104-137 | Factual; Gap (decision 5 unchanged) | No |
| A3-INV-27 | §4.1 W1 rows (419-422); §4.2.4 "Current metadata" (601, 616, 631, 646) | W1 metadata listed without `actorRoles` | Add `actorRoles` (the actor's sorted role names, or `[]`) to all four W1 types. Its permissibility stays Open (S41, NF-03) | F13R:41-49, 67, 90, 112, 158 | Factual; classification Open | No |
| A3-INV-28 | §4.2.3 (574-577) | W1 refs `f5_automated_data_logging.sql:53-68`, `:71-78`, `:80-88`, `:90-113` | F13R:51-77, 79-95, 97-117, 119-162 | F13R | Factual | No |
| A3-INV-29 | §4.2.3 (581) | `approval_approved` `F19I:1503-1544` | `:1427-1545`. This includes the final-stage branch with the "approval chain is complete" message | F19I:1427-1545 | Factual | No |
| A3-INV-30 | §4.2.4 (602, 631, 632) | `browser-submission.ts:13-19`; "`metadata` is not a tracked field (`f5_automated_data_logging.sql:26-38`)"; `initialize-workflow.ts:150-161` | `:12-16`; F13R:5-25 (still untracked); `:151-163` | as cited | Factual | No |
| A3-INV-31 | §4.2.4 `request_updated` (646, 651) | "`changes` stores `{from, to}` for each changed tracked field"; the privacy cell names only the D16, financial and other fields | Add that on `main` the tracked fields also include `user_id` and `request_number`, with values stored (NF-04) | F13R:22-23, 130-136 | Factual; Gap (D248 and D277 unchanged) | No |
| A3-INV-32 | §4.2.4 `request_updated` actor (647) | "In `src/`, only W6's update produces it" | "No `src/` path produces it. W6 has no `src/` caller, and the `initializeWorkflow` routing write changes only untracked `routed_to` and `metadata`. It is produced by W6 or by a direct update" | `git grep f19_amend_request_workflow` (test only); initialize-workflow.ts:151-163; F13R:5-25 | Factual | No |
| A3-INV-33 | §4.2.4 `attachment_removed` actor (677) | "possible through the API for the attachment owner or an admin" | "only for the uploader while the parent request is visible; no administrator branch (U-3 open)" | F20A:50-51, 101-112 | Factual; U-3 Open | No |
| A3-INV-34 | §4.2.3 and §4.2.4 proposed rows (577, 652, 653) | "for all eleven tracked fields"; "validated against the eleven tracked fields" | §8.4 note only: on `main`, `f5_tracked_fields()` returns 13 fields, adding `user_id` and `request_number`. Whether the D248 and D249 proposals cover those two (compare D277) is **undecided**. The proposed-specification rows and D248, D249 and D277 stay unchanged | F13R:5-25 | Open | D/FU rows: note only |

**§4.2.5 gap table, §4.2.6 and §7.1**

| ID | Section (INV line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-INV-35 | S27 (784) | `f5_automated_data_logging.sql:26-38` | F13R:5-25 (effective tracked fields) and F13R:97 (only `routed_to` triggers `routing_changed`) | F13R:5-25, 97-117 | Factual | No |
| A3-INV-36 | S39 (796) | `20261015130000_f5_automated_data_logging.sql:72-89` | F13R:79-117. The F19I W4 references on the same row are correct | F13R:79-117 | Factual | No |
| A3-INV-37 | S38 (795); D289(7) (1247) | `src/lib/requests-data.ts:31` | `:30` (status union) and `:70` (`completed` label). For 1247 this is a §8.4 note only; the D289 row is unchanged | requests-data.ts:30, 70 | Factual | 1247: D row, note only |
| A3-INV-38 | S33 (790); §4.2.6 identity row (816); §8.4 D277-D279 note (1517) | "at commit `c00dbc1` ... no event; where the F13 audit migration ... is applied ..." | State as current: "On `main`, W1 records previous and new `user_id` and `request_number` values (F13R:22-23, 130-136); `requester_profile_id`, `workflow_revision` and `workflow_triggered_at` changes write no event; no guard exists." D277 is unchanged | F13R:22-23, 122-160 | Factual; Gap (D277 unchanged) | No |
| A3-INV-39 | §7.1 (944) | F19.5.4.1 privilege matrices "Expect current `service_role` and `authenticated` privileges" | "Encode pre-F13 expectations (`verification/f19_5_4_1_security_hardening.sql:202-217, 441-447`), already inconsistent with F13 on `main`; see G12." Unresolved; not edited | as cited; F13P:44-48 | Open | No |
| A3-INV-40 | §7.1 (945) | Runner snapshot `verification/f19_5_4_1_disposable_db.sh:93-111` (correct) | Add: "the runner applies every pre-hardening migration, F13 included (`:66-71`), then seeds a client event as `authenticated` (`:84-92`). From source alone, that seed would be refused on `main` (predicted, not run); see G12" | disposable_db.sh:66-71, 84-92; F13P:44-48 | Open | No |
| A3-INV-41 | §7.1 (946) | `f19_2_status_guard_concurrency.sh` "runs against a local stack rather than a new disposable container" | "designed for the local stack (`:2-5`), and also invoked against the disposable container by `verification/f19_5_4_1_disposable_db.sh:124`" | as cited | Factual | No |

**§8 notes and decision rows**

| ID | Section (INV line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-INV-42 | D212(9) (1170); D276(8) (1234); §8.4 notes (1506, 1516) | Observations of a local-storage prototype fallback reported as success (D276 cites `submission-service.ts:140-245`) | Add a §8.4 note: "On `main` there is no submission prototype fallback. An insert failure returns an error (`submission-service.ts:140-148`), and the success path is `:127-238`. D212 and D276 are unchanged; FU63 and D321(6) stay open." Reword the 1506 and 1516 note text to "at `c00dbc1`, ..." | submission-service.ts:127-238, 140-148; commit `30911b8` | Factual; Open preserved | 1170, 1234: D rows, note only |
| A3-INV-43 | §8.4 D204-D208 note (1505) | `src/services/request-submission.ts:88-105`, `:133-144`, `:187`, `:97-104`; `browser-submission.ts:13-33`; `initialize-workflow.ts:197` | `src/lib/requests/submission-service.ts:130` (insert), `:170-177` (attachment link), `:201` (workflow start), `:54-58` (duplicate-number recovery, inside `:45-67`); `browser-submission.ts:12-43`; `initialize-workflow.ts:198` (stored at `:264`) | as cited | Factual | No (note text) |
| A3-INV-44 | §8.4 D277(6) note (1397) | Covered by INV-23 | No new change. INV-23 was verified correct | F13R:22-23, 130-136 | Factual | No |

#### 7.3.2 `F20_Audit_Data_Classification.md`

| ID | Section (CLS line) | Existing statement or reference | Proposed correction | Evidence (`origin/main`) | Class | Affects decision? |
|---|---|---|---|---|---|---|
| A3-CLS-01 | §2.2 Actor UUID row (48) | "Fetched but not displayed by the app" | "Used to derive a displayed actor label: the profile display name, otherwise `User (<8-character prefix>)`, and 'System' when NULL (§3.1; NF-05)" | `src/lib/activity-data.ts:52-91`; `RequestDetailDialog.tsx:461` | Factual; NF-05 Open | No |
| A3-CLS-02 | §2.2 Request description row (61) | `{changed: true}` only (`f5_automated_data_logging.sql:96-97`) | F13R:124-128 | F13R:124-128 | Factual | No |
| A3-CLS-03 | §2.2 Client event content row (73) | "Possible today through the RLS INSERT policies" | "The migrations drop both INSERT policies and revoke INSERT from `authenticated` (explicit, F13P:29-34, 44-48). Whether any other non-owner role, `service_role` included, holds INSERT is unverified. Any non-owner insert accepted by the provenance guard is marked `source: client` (F1942:113-137)" | as cited | Factual; Gap (decision 5 unchanged) | No |
| A3-CLS-04 | §3.1 (468, 473) | "The only reader in the application is `useRequestActivity`"; "no other application code ... reads `workflow_events`" | Add: "The exported legacy `runInitializeWorkflow` also selects from `workflow_events` (`run-initialize-workflow.ts:104-109`). Its only importer found in `src/` is a test, so it is not an active reader (NF-06)" | run-initialize-workflow.ts:104-109; initialize-workflow.ts:7; initialize-workflow.test.ts:3 | Factual | No |
| A3-CLS-05 | §3.2 Requester row (481) | "The UI shows messages only" | "The UI shows message, event type, timestamp and an actor label (§3.1)". This extends CLS-05 | `RequestDetailDialog.tsx:453-461` | Factual | No |
| A3-CLS-06 | §3.2 Reviewer row (482) | "`leadership` is included through `public.f16_is_admin_or_reviewer()`" | "through the inline role check in `f16_can_view_approval_stage`, used by the current SELECT policy. The population is unchanged (D15)" | F13H:13-19; F16S:134-161 | Factual | No |
| A3-CLS-07 | §3.2 `service_role` row (484) | "`service_role`, owner, superuser \| all \| Bypass RLS" | "Owner and superusers read all rows. No migration grants `service_role` any privilege on `workflow_events`; whether it holds SELECT is unverified. `BYPASSRLS` would exempt it from RLS but grants no table privilege" | §0.1; F13P:44-48 | Factual; runtime unverified | No |
| A3-CLS-08 | §4 P6 (547) | "The application fetches `metadata` and `actor_user_id` without displaying them" | "fetches `metadata` without displaying it; `actor_user_id` is used to derive a displayed actor label (§3.1; NF-05)". D144 text unchanged | activity-data.ts:52-91 | Factual; NF-05 Open | No |

Classification-document notes that mirror inventory items, so no separate ID is needed:

- the CLS:247 observation qualification uses the A3-INV-38 and INV-23 wording;
- CLS §2.9 receives the A3-INV-42 note (D276 copy at CLS:398) and the A3-INV-37 note (D289 copy at CLS:411).

### 7.4 References that cannot be verified from repository source alone

| Topic | Where | Why |
|---|---|---|
| Effective role privileges (`service_role`, `anon`, `authenticated`, owner) on `workflow_events`, `financial_requests`, `request_attachments` | INV §2.4, §5.2, §5.5, §6 G1/G2/G5; CLS §3.2 | Effective privileges depend on the database; migrations establish only explicit grants and revokes (§0.1) |
| Function and table ownership; the guard's owner test | INV §3 (97), §5.3 (873), §5.5 (899) | Ownership is deployment state |
| Which database role server-function RPCs run as; what `auth.uid()` returns under `service_role` or the owner | INV §3 (108), §3.1 (113), §3.7 W1 item 4, §3.11 (359) | Determined at runtime from the token and connection |
| Transaction, rollback and trigger-firing behaviour | INV §3.7 (203), W3 and W5 item 11, §4.2.4 (604) | PostgreSQL runtime semantics; the documents already mark these "needs runtime testing" |
| Whether VP, the F19.5.4.1 script and the runner pass or fail on `main` | G12, §7.1 | Predicted from source only; running them is not authorized (C1, C7) |
| `docs/F19_Security_Hardening.md:92,111` (`service_role` "all table privileges") | INV §2.4 (92) | The lines exist and say this, but they are documentation, not privilege evidence |
| `verification/f19_5_6/evidence/F19_5_4_historical_workflow_and_security_audit.md:82` | §0.1, INV-19 | Its basis was not re-examined |
| Cross-references between the two F20 documents, and the INV:7 and CLS:6 companion links | both | Both documents are untracked and absent from `origin/main` |
| Deployed callers of W6 outside this repository | INV §3.12 check 7 | Requires deployment evidence (D213) |
| How `profiles` RLS affects the labels requesters see at runtime | CLS §3.1 (new text) | The source shows a requester can read only their own profile (F16R:57-64); the rendered result is runtime |

### 7.5 Additional observations (not corrections to the documents)

- `src/lib/efficiency-metrics.ts:34-35, 110` contains code comments describing `workflow_events` as "writable by requesters and reviewers". They are stale since F13. This is source, not documentation, and changing it is not authorized (C3).
- D145(8) (INV:1103; CLS:267) says F20 stays on its feature branch until the F19 integration requirements are met. F19 is now merged on `main`. This is decision text, so it is recorded only as context and the row is not edited.
