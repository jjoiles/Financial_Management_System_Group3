# F20 Attachment Authorization Implementation Plan

**Feature context:** F20 Immutable Audit Logs (#20); focused remediation of the cross-user attachment insertion defect
**Status:** Approved for implementation by the project owner on 2026-12-02, for local and disposable verification only. U-7 is closed: Approach A selected. G1 to G4, G6 and G7 are approved constraints; G5 is deferred; G8 is closed with option G8-c; the residual risks in section 3.3 are accepted. Hosted inspection and deployment are not authorized (U-6).
**Repository basis:** planned on branch `feature/f20-immutable-audit-logs`, commit `c00dbc1`. **Implementation basis:** branch `fix/f20-attachment-authorization`, created from `origin/main` at `7662ccc` (contains every F19 migration plus later merged work, including the F13 audit migrations and the rewritten submission path). File and line references in sections 2 to 4 were taken at `c00dbc1`; implementation re-verifies them on the implementation basis.
**Governing requirements:** [F20_Attachment_Authorization_Decision_Record.md](F20_Attachment_Authorization_Decision_Record.md), approved requirements AA-1 to AA-8 (2026-12-02)
**Related documents:** [F20_Security_Finding_Cross_User_Attachment_Insert.md](F20_Security_Finding_Cross_User_Attachment_Insert.md), `F20_Audit_Event_Inventory.md` (F20 working document, not included in this change), [F21_RBAC_Role_Permission_Matrix.md](F21_RBAC_Role_Permission_Matrix.md), [F19_Security_Hardening.md](F19_Security_Hardening.md)

Status labels used in this plan:

- **Approved requirement:** an approved AA requirement from the decision record, or an existing approved D-series decision.
- **Approved constraint:** an implementation constraint approved by the project owner on 2026-12-02 (previously labelled "proposed constraint").
- **Deferred:** considered and intentionally left out of the initial implementation.
- **Unresolved:** an open project-owner decision (U-series) that this plan does not decide.

SQL fragments in this plan describe conditions. They are not final migration text.

## 1. Constraints carried into the plan

- **Approved AA requirements:**
  - AA-1: uploads to own requests only.
  - AA-2: visibility follows authorization to view the parent request.
  - AA-3: uploader deletion only while authorized for the parent request; request ownership alone grants no deletion of another user's attachment.
  - AA-4: uploads limited to initial submission.
  - AA-5: focused remediation coordinated with F20.
  - AA-6: local and disposable verification before any hosted inspection.
  - AA-7: coordinate with D277 without changing it.
  - AA-8: role-based principles; current broad staff visibility retained.
- **Unresolved items this plan must not decide:** U-1, U-2, U-3, U-4, U-5, U-6, U-8, U-10. U-7 is closed: Approach A selected by the project owner on 2026-12-02.
- **Existing approved decisions that must not be contradicted:** decision 5, D1, D2, D15, D19, D144, D157, D218 to D222, D225, D272, D277 to D279, D309, D340, and the open W2 design question (D272(6), D309(6), D340(12)).
- **D277:** approved but not implemented. No guard yet protects `user_id` or the other identity columns, and the enforcement mechanism is open (D277(6), D277(7)). This remediation neither completes nor changes D277.
- **Repository rules (`AGENTS.md`):** authorization helpers callable by authenticated users bind checks to `auth.uid()`, keep anonymous execution revoked and preserve table RLS; generated schema files stay untouched.
- **Verification rules (D145):** database tests run only in newly created disposable environments; regression tests, type checks and lint are required before integration; `verification/debug_claim.sql` is never touched.

## 2. Current state

| Area | Current behaviour | Evidence |
|---|---|---|
| `request_attachments` INSERT | `WITH CHECK (auth.uid() = user_id)`; no check on `request_id` or `file_path` | base migration `supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:156-158`; reproduced in the security finding |
| `request_attachments` SELECT | own rows, or `f16_is_admin_or_reviewer()` | `20261114012543_f16_fix_request_access_policies.sql:59-70` |
| `request_attachments` DELETE | own rows, or `f16_is_admin()` (any row) | same file, `:73-84` |
| `request_attachments` UPDATE | no policy | base migration |
| `request_attachments` CHECK constraints | `file_path NOT LIKE '%..%'`; file-name length; non-negative size | `20261015120000_f22_data_validation_gateways.sql:91-97` |
| `request_attachments` table privileges | not set by any migration; in the disposable image, `anon`, `authenticated` and `service_role` each held DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE; hosted unknown | security finding, section 4 |
| Storage bucket `request-attachments` | private | base migration `:189-191` |
| Storage SELECT | top folder equals caller, or `is_admin_or_reviewer(auth.uid())` | base migration `:193-198` |
| Storage INSERT | top folder equals caller; request-ID segment unchecked | base migration `:200-205` |
| Storage UPDATE | top folder equals caller (overwrite allowed) | base migration `:207-216` |
| Storage DELETE | top folder equals caller, or `has_role(auth.uid(), 'admin')` | base migration `:218-223` |
| Production upload path | uploads the object first, then inserts the row; `request_id` is the request the same call just created; `user_id` is the session user; path `{userId}/{requestId}/{ts}-{name}`; `upsert: false`; insert without `.select()` | `src/lib/requests/submission-service.ts:152-189`; `src/lib/requests/browser-submission.ts:29-34`; `src/lib/file-validation.ts:202-214` |
| Application read path | request lists embed `request_attachments(count)`, so the count shown is filtered by the SELECT policy | `src/lib/requests-data.ts:112-114, 163` |
| Application delete or download path | none | repository search |
| Application helpers | `authorizeFinancialRecordAndFileAccess` (owner-only uploads) is unused in production; `authorizeBackendOperation` lets `attachments:read_all` override owner scoping for `attachments:upload_own` | `src/lib/rbac.ts:517-521, 568-583, 597-651` |
| F4 | `SECURITY DEFINER` AFTER INSERT OR DELETE; writes parent `metadata` counts; no ownership check; suppresses `check_violation` and `raise_exception` | `20261016120000_f4_automated_metadata_generation.sql:131-167` |
| W2 | `SECURITY DEFINER` AFTER INSERT OR DELETE; `attachment_added` or `attachment_removed` with `auth.uid()` actor and the file name; no parent lock | `20261015130000_f5_automated_data_logging.sql:123-171` |
| Existing identity-related protections | S1 `created_at` guard; status guard; F19.5.4.1 privilege matrix for five F19 tables (not `request_attachments`) | `20261119120100_f19_5_4_1_security_hardening.sql`; `20261119072711_f19_2_decision_status_guard.sql:397-530` |

## 3. Recommended approach (U-7): Approach A

**Status:** Selected by the project owner on 2026-12-02 (U-7 closed).

Approach A rewrites the `request_attachments` RLS policies and the Storage RLS policies for the `request-attachments` bucket so that both enforce AA-1, AA-2 and AA-3 with the same ownership and namespace rules. In scope:

- rewrite the attachment INSERT, SELECT and DELETE policies (section 4.1);
- correct Storage authorization to enforce ownership and the caller/request namespace (section 4.2);
- disable Storage overwrite and replacement (section 4.3);
- remove administrator deletion of other users' attachments during this remediation (section 4.4);
- apply a reviewed least-privilege grant set to `request_attachments` (section 4.5);
- preserve the existing broad staff request visibility;
- no RPC-based upload architecture;
- the guard trigger deferred as a defense-in-depth option (section 4.9).

### 3.1 Approaches compared

| Criterion | A. Rewrite attachment and Storage RLS | B. Trusted attachment RPC | C. Guard trigger | D. A plus C |
|---|---|---|---|---|
| Closes the reproduced defect for `authenticated` callers | Yes | Yes | Yes | Yes |
| Implements AA-2 visibility and AA-3 deletion | Yes | Only if reads and deletes also move behind RPCs; otherwise still needs A | No (a trigger cannot filter reads) | Yes |
| Constrains `service_role` | No (it bypasses RLS) | Only if its direct DML is also revoked | Yes, unless exempted | Partly |
| Alignment with D157 and D309 | Partial: authorized direct insert | Strong: a trusted entry point | Partial | Partial |
| Decides parts of the open W2 trusted-entry-point design | No | Yes | No | No |
| Application changes | None required | Required (RPC call; typed wrapper because generated types stay untouched) | None | None |
| Storage coverage | Yes, through Storage policies | Still needs Storage policies; the upload stays outside the database transaction (D272(4)) | No | Yes |
| Effort and test burden | Lowest | Highest | Moderate | Moderate |
| Main risk | Policies depend on the `financial_requests` SELECT policy; drift if that changes | Large change surface overlapping unresolved F20 decisions | Duplicated logic; must handle owner-role and `SECURITY DEFINER` callers | Two mechanisms to keep consistent |

### 3.2 Why Approach A

- **It implements all three approved rules.** It is the only option that implements AA-1, AA-2 and AA-3 together for both database rows and Storage objects. A trigger cannot restrict reads, and an RPC alone leaves reads and Storage to policies anyway.
- **It does not decide the open W2 design.** D309 requires attachment changes to use trusted entry points or another explicitly approved architecture *eventually*; how W2 receives trusted operation identity across the storage/API boundary remains open (D272(6), D309(6), D340(12)). An RPC introduced now would fix the entry point, its operation identity, its relation to the Storage upload and its retry behaviour before that design is made. Approach A changes only who may write and read, and leaves the write path where it is, so the later F20 design can still choose any entry point.
- **Accepted tradeoffs.**
  - Attachment writes remain direct client writes, authorized but not yet on a trusted path (D157, D309 remain to be met by F20).
  - `service_role` is not constrained by RLS.
  - Correctness depends on the `financial_requests` SELECT policy, which T12 in section 7 tests explicitly.

### 3.3 Residual risk statement

**Status:** Accepted by the project owner (2026-12-02).

Approach A narrows who may write and read attachment metadata and Storage objects through ordinary authenticated access. It does **not** eliminate every possible unauthorized database write. After this remediation:

- **RLS protects ordinary authenticated operations only.** The new policies govern the `authenticated` and `anon` roles, which is how the application and direct PostgREST callers reach the database.
- **Privileged roles bypass RLS.** `service_role` bypasses RLS, as do the table owner and superusers. Their privileges on `request_attachments` and Storage are unchanged by this remediation (inventory G5 and D8 remain separate concerns). Nothing in the application uses `service_role` today, but a holder of that credential, or of owner access, can still write attachment rows and events.
- **Direct client writes remain.** Authenticated users still insert and delete attachment rows and Storage objects directly. The writes are now authorized, but they are not on a trusted server-side path, so the D157 trusted-path direction and the D309 trusted-entry-point requirement are **not** completed by this remediation.
- **The W2 trusted-operation identity design remains unresolved.** Attachment events still carry no trusted operation identity, and how W2 will receive one across the Storage/API boundary is still open (D272(6), D309(6), D340(12)).
- **Self-scoped inconsistencies remain possible.** A caller can still create a metadata row for their own request without a Storage object (section 4.12), and row and object deletion can diverge (section 4.13). In the other direction, an **orphaned Storage object** with no metadata row remains possible when an upload succeeds and the metadata insert then fails, including when the Storage server has normalized an unclean path that the metadata policy then rejects (sections 4.12 and 4.14, C-7). After the remediation these affect only the caller's own requests, not other users'.
- **Staff can copy readable attachments into their own request (accepted residual risk, 2026-12-02).** Under the retained broad staff visibility (AA-2, AA-8), a reviewer can read another user's attachment and, through the Storage copy operation, create a copy in the reviewer's own request namespace (T18-8a). This grants no access to the original request and does not bypass destination ownership validation, but it creates a file-provenance concern (section 4.14).
- **Other open items are unchanged:** initial-submission timing is not enforced in the database (U-4); existing records are not yet assessed (U-5, section 5); hosted parity is unknown (U-6); D277 is approved but not implemented, so staff can still change the request owner on which the attachment rules depend (C-1).

Storage path normalization (section 4.14) is **not** a cross-user bypass: every normalized object is stored under a valid path in the caller's own request namespace.

The remediation should therefore be described as closing the reproduced cross-user insertion defect for ordinary authenticated access and aligning Storage with the approved rules, not as a complete trusted-write architecture for attachments.

## 4. Proposed changes

All database changes go in one new migration in `supabase/migrations/`, ordered after `20261119130000_f19_5_4_2_event_provenance.sql`. No existing migration is edited.

### 4.1 `request_attachments` RLS policies

| Policy | Current | Required | Proposed condition | Tests |
|---|---|---|---|---|
| INSERT | `auth.uid() = user_id` | AA-1 | (1) `user_id = auth.uid()`; (2) the referenced request exists and its `user_id = auth.uid()`; (3) `file_path` is in the caller/request namespace: exactly three `/`-separated segments, the first equal to `auth.uid()::text`, the second equal to `request_id::text`, the third non-empty | T1 to T8 |
| SELECT | own rows, or staff | AA-2, AA-8 | the caller may view the parent request, evaluated through the `financial_requests` SELECT policy (owner, or `f16_is_admin_or_reviewer()`); the uploader-only branch is removed | T9 |
| DELETE | own rows, or `f16_is_admin()` | AA-3, G1 | `user_id = auth.uid()` and the caller may view the parent request; no administrator branch (section 4.4) | T10, T11 |
| UPDATE | none | G3 (Storage): no in-place object overwrite or replacement. Separately, `request_attachments` metadata has no UPDATE policy or authenticated UPDATE grant under G4. AA-4: initial-submission timing is a separate application-level requirement; database enforcement remains unresolved (U-4). | no policy; UPDATE privilege revoked (section 4.5) | T14 |

**How ownership is evaluated.** Ownership check (2) can be written as a subquery on `financial_requests` evaluated under the caller's RLS, or as a `SECURITY DEFINER` helper bound to `auth.uid()` with anonymous execution revoked (AGENTS.md; precedent `f16_can_view_approval_stage`, `20261113160000_f16_sla_stage_tracking.sql:134-173`). Either way the condition must be "owned by the caller", not "visible to the caller", so that staff visibility of every request does not let staff insert on other users' requests. The choice between subquery and helper is an implementation detail to settle when writing the migration.

**Dependencies:**

- `user_id` ownership can currently be reassigned by staff (C-1). Attachment access then follows the new owner, which approved AA-8 scenario 8 already describes. D277 enforcement is not part of this remediation.
- Rule (3) makes the existing fixture `verification/f19_5_4_2_event_provenance.sql:329-331` fail, because it builds its path from the request ID followed by `/quote.pdf`. **Completed:** the fixture now builds `{owner}/{request}/quote.pdf` (`verification/f19_5_4_2_event_provenance.sql:331`; section 10).
- AA-4 timing is not enforced by these conditions (U-4; section 4.3).

### 4.2 Storage authorization and namespace validation (G2)

**Status:** Approved constraint (G2).

The production path writes objects to `{auth.uid()}/{request_id}/{timestamp}-{sanitized name}` (`src/lib/file-validation.ts:202-214`). Validating only the first folder, as today, lets a caller place objects under any request ID, including another user's. The rules below bind every segment that carries meaning.

| Storage policy (bucket `request-attachments`) | Proposed condition | Tests |
|---|---|---|
| INSERT | `bucket_id = 'request-attachments'`; `storage.foldername(name)` has exactly two elements; element 1 equals `auth.uid()::text`; element 2 equals the text of a `financial_requests.id` whose `user_id = auth.uid()` | T13, T22 |
| SELECT | element 2 names a request the caller may view (owner, or staff through `f16_is_admin_or_reviewer()`); preserves broad staff visibility | T13 |
| UPDATE | no policy for this bucket (section 4.3) | T13 |
| DELETE | element 1 equals `auth.uid()::text` and element 2 names a request the caller may view; no administrator branch (section 4.4) | T13 |

**Agreement between Storage and metadata authorization.** The INSERT rules in sections 4.1 and 4.2 use the same three facts:

- the caller is the uploader;
- the request belongs to the caller;
- the path is `{caller}/{request}/{file}`.

As a result, an object and its metadata row can only be created under the same ownership and namespace.

| Property | Metadata policy (4.1) | Storage policy (4.2) |
|---|---|---|
| Caller is the uploader | `user_id = auth.uid()` | folder 1 = `auth.uid()` |
| Request belongs to the caller | `request_id` owned by caller | folder 2 owned by caller |
| Correct namespace | `file_path` = `{caller}/{request_id}/{file}` | object name = `{caller}/{request}/{file}` |
| Cannot reference another user's request | ownership check on `request_id` | ownership check on folder 2 |

**Optional stronger binding (decision G8).** Requiring that a Storage object named `file_path` exists before a metadata row can be inserted is analysed in section 4.12.

The plan recommends the namespace rules above as the required minimum and leaves object-existence binding as a decision for the project owner.

**Legitimate exceptions found in the repository:** none.

- Every production and legacy upload path writes `{userId}/{requestId}/{file}`.
- Prototype-mode attachments use `prototype://…` paths and are stored only in browser local storage, never in Storage or `request_attachments` (`src/lib/requests/browser-submission.ts:52-71`).
- Staff upload only to their own requests, under the same rule (AA-1).
- `service_role` and the table owner bypass RLS and are not exceptions created by these rules.
- Existing objects or rows with other path shapes are not affected by INSERT rules, but may become unreadable under the new SELECT rule. That is part of the pre-rollout assessment (section 5).

The real Storage server normalizes some unclean paths before these policies are evaluated, and staff can copy readable objects into their own request namespace; both behaviours were observed in T18 and are recorded in section 4.14.

### 4.3 Storage overwrite and replacement (G3)

**Status:** Approved constraint (G3); U-4 remains unresolved.

Overwrite and replacement are disabled for this remediation, because AA-4 limits uploads to initial submission and no approved replacement workflow exists.

| Mechanism | Can enforce | Cannot enforce |
|---|---|---|
| Storage policy: no UPDATE policy for the bucket | No in-place overwrite (`upsert: true` or object update) | Delete followed by a new upload to the same request namespace, which INSERT and DELETE policies still allow while the caller owns the request |
| Storage policy: namespace and ownership (4.2) | Objects only under the caller's own request | Whether the upload happens during initial submission |
| Database policy on `request_attachments` (4.1) | Metadata only for the caller's own request and namespace; no UPDATE of rows | Whether the insert happens during initial submission |
| Initial-submission timing, in Storage or in the database | — | Requires a trusted predicate for "initial submission" (for example, a request state before workflow initialization). The existing initialization helper `f19_request_has_initialized_workflow` is revoked from `authenticated` (`20261119030549_f19_2_workflow_integrity.sql:209-214`), so a policy would need a new helper bound to `auth.uid()`. Whether to enforce timing at the database level at all is **U-4 (unresolved)** |

The application already uploads with `upsert: false` and never overwrites. How the Storage API maps `upsert`, move and copy onto `storage.objects` operations cannot be established from the repository and needs a Storage API test (section 6).

### 4.4 Administrator deletion (G1)

**Status:** Approved constraint (G1); U-3 remains unresolved.

- Administrators cannot delete other users' attachments during this remediation. The DELETE policies (4.1, 4.2) have no administrator branch.
- Uploader deletion is preserved under approved AA-3, only while the uploader remains authorized to access the parent request.
- Exceptional administrator deletion is not implemented until U-3 is separately resolved.

| Aspect | Current DELETE policy | Proposed during this remediation |
|---|---|---|
| Uploader | may delete own rows and objects regardless of request access | may delete only while authorized to view the parent request |
| Administrator | may delete any row (`f16_is_admin()`) and any object (`has_role(..., 'admin')`) | may delete only their own uploads, on the same terms as other uploaders |
| Request owner deleting another user's attachment | not allowed | not allowed (AA-3) |
| Exceptional deletion | through the administrator branch | none until U-3 is resolved |

**Impact.** No application path performs administrator deletion today, so no workflow is removed. Consequences:

- An attachment whose uploader has lost request access, or a row created through the defect, cannot be deleted by ordinary users or administrators until U-3 or U-5 defines a path.
- Ordinary removal must not be used to rewrite history in any case (D1, D2, D220).
- The existing assertion `verification/f19_5_4_2_event_provenance.sql:333-335` (owner removes own file) remains valid.

### 4.5 `request_attachments` table privileges (G4)

**Status:** Approved constraint (G4), subject to the pre-check below.

**Pre-check before revoking.** No migration sets privileges on `request_attachments`, so the effective grants come from platform defaults. The first implementation step records the actual grants in a new disposable environment from catalog queries. The hosted grants remain unknown until separately authorized inspection (U-6). Nothing is revoked blindly.

| Privilege | Needed by | `authenticated` (proposed) | `anon` (proposed) | Notes |
|---|---|---|---|---|
| INSERT | production upload: row insert after the Storage upload (`browser-submission.ts:32-34`) | keep (governed by 4.1) | revoke | — |
| SELECT | request lists: embedded `request_attachments(count)` (`requests-data.ts:163`) | keep (governed by 4.1) | revoke (recommended, G7; section 4.11) | The insert runs without `.select()`, so it is not expected to need SELECT; to be confirmed by test |
| DELETE | approved AA-3 uploader deletion; asserted by `verification/f19_5_4_2_event_provenance.sql:168-169` | keep (governed by 4.1) | revoke | No application delete path exists today |
| UPDATE | none: no policy, no workflow, no approved replacement (AA-4) | revoke | revoke | — |
| TRUNCATE | none; not governed by RLS and bypasses row triggers (no W2 or F4) | revoke | revoke | Observed but untested (C-9) |
| TRIGGER, REFERENCES, MAINTAIN (PostgreSQL 17+) | none | revoke | revoke | Follows the F19.5.4.1 S2 pattern |

**Trusted server-side operations are not affected:**

- F4 and W2 are `SECURITY DEFINER` triggers that run as the table owner.
- Request-cascade deletion is performed by the owner or `service_role` (**Inference** for the privilege context of referential actions).
- `service_role` privileges are unchanged in this remediation; broad `service_role` privileges are the separate F20 concern G5 in the inventory (section 6), and no application code uses `service_role`.

### 4.6 Application authorization helpers and the production upload path

| File | Current | Proposed change | Tests |
|---|---|---|---|
| `src/lib/rbac.ts:517-521, 568-583` | `attachments:read_all` overrides owner scoping for `attachments:upload_own` | Remove that override so both helpers deny cross-user uploads for every role (AA-1) | T16 |
| `src/lib/requests/submission-service.ts:152-189` | attaches only to the request it created, in the required namespace | No change required. Calling `authorizeFinancialRecordAndFileAccess` before upload is optional and adds no security, because the database is the boundary | existing tests stay green; T19 |
| `src/lib/requests/browser-submission.ts:29-34` | Storage upload with `upsert: false`, then row insert | No change under Approach A | T18, T19 |
| `src/services/request-submission.ts` | legacy, unreferenced, same path shape | Out of scope; the new policies apply to it automatically | — |

No generated type files change under Approach A.

### 4.7 F4 (`f4_sync_attachment_metadata`)

No change. Once the INSERT policy rejects cross-user rows, the AFTER trigger never fires for them, so it cannot update another user's request metadata (verified by T2 to T5). F4's error suppression is out of scope.

### 4.8 W2 (`f5_log_request_attachment`)

No change. Without accepted cross-user rows, W2 cannot write misleading events on other users' requests (T2 to T5). Several items remain F20 work and are not pre-empted:

- file-name minimization (D219, D225);
- the parent-request lock (D19);
- operation identity (D309, D340, the open W2 design).

### 4.9 Guard trigger (G5)

**Status:** Deferred. No trigger is created or modified.

- **RLS stays the primary authorization boundary.** RLS is the mechanism that governs reads as well as writes, and it already governs every PostgREST path the application uses. AA-2 and AA-3 are visibility and deletion rules that only policies can enforce, and one mechanism is easier to reason about and test.
- **A trigger could add defense in depth.** A BEFORE INSERT guard that rejects rows whose `request_id` is not owned by `user_id` would hold even if a future policy change loosened the INSERT rule. Like the F19 guards, it could also apply to owner-role and `service_role` writes.
- **Prerequisites before adding one:**
  - the trigger would run inside `SECURITY DEFINER` functions and owner sessions;
  - it would apply to `service_role`, which bypasses RLS;
  - it may interact with future trusted operations from the W2 design.

  Its exemption rules must therefore be designed together with the trusted server-side operation model (D157, D309, D340) and the `service_role` governance question. Doing that now would partly decide the open W2 design.

### 4.10 Out of scope

D277 enforcement, U-10 ownership transfer, the open W2 design, D19 sequencing, D219 and D225 event content, AA-4 database enforcement (U-4), handling of existing records (U-5, beyond the assessment in section 5), hosted inspection (U-6), `service_role` privilege narrowing, retirement of the legacy submission stack, the orphaned-object problem (C-7), and any production attachment-deletion workflow (section 4.13).

### 4.11 Anonymous SELECT on `request_attachments` (G7)

**Status:** Approved constraint (G7).

| Aspect | Finding |
|---|---|
| Current grants | No migration grants or revokes privileges on `request_attachments`. In the disposable image, `anon` held DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE and UPDATE from platform defaults. Hosted grants are unknown (U-6) |
| Effective access today | No RLS policy targets `anon`, so `anon` reads return no rows; the grant has no legitimate effect |
| Application dependencies | None found. The only application read of `request_attachments` is the embedded count in request lists, which runs only for a signed-in user (`src/lib/requests-data.ts:140`, `:161-163`). No route, component or service reads attachments without a session |
| Precedent | F19.5.4.1 kept `anon` SELECT on its five tables ("SELECT is unchanged for every role"). Revoking it here is a deliberate, documented difference for this table |

**Recommendation:** revoke `anon` SELECT on `request_attachments`, unless a documented application requirement shows that anonymous users need it. None is known.

**Potential effects of revocation:**

- An unauthenticated read of `request_attachments`, or of `financial_requests` with the attachment count embedded, fails with a permission error instead of returning no rows. No current application path makes such a call.
- Authenticated access is unaffected.
- Supabase internal services do not read this table through `anon` (**Inference**; confirmed only by the Storage API and application tests).

**Verification in a disposable environment:**

- `has_table_privilege('anon', 'public.request_attachments', 'SELECT')` is false after the migration.
- A query as `anon` fails with insufficient privilege.
- The authenticated request-list query with the embedded count still succeeds.
- The application integration test (T19) still passes.

These checks are T14 and T23.

### 4.12 Metadata rows without a Storage object (G8)

**Status:** Closed by the project owner on 2026-12-02: option G8-c selected; G8-d recorded as the long-term direction.

**How it can happen.** The production path uploads the object first and inserts the row only after a successful upload (`src/lib/requests/submission-service.ts:161-179`). A direct metadata INSERT does not have to follow that order. Under Approach A, a caller can still insert a row for their own request, in the correct namespace, without ever uploading an object. That single insert produces three inconsistencies:

- **An attachment row with no object.** No policy checks that `file_path` names an existing object.
- **An inaccurate count.** F4 counts rows, not objects, so the request's `metadata.attachmentCount` and the request-list count include the phantom row.
- **A misleading event.** W2 writes `attachment_added` for an object that does not exist. Under F20 this event would later become protected history (D19, D20).

After Approach A this is limited to the caller's own requests. It is a self-scoped integrity problem, not a cross-user authorization defect.

**Options without an RPC or trusted entry point:**

| Option | How | Benefits | Costs and risks |
|---|---|---|---|
| G8-a: existence check in the metadata INSERT policy | `WITH CHECK` also requires that `storage.objects` contains a row in bucket `request-attachments` whose name equals `file_path`, evaluated as the caller | Prevents phantom rows at insert time; no application change; no RPC | Couples a `public` policy to Storage's internal table, whose columns differ between Storage versions; depends on the caller's grants and policies on `storage.objects`, which are platform-managed (**Unverified**); cannot be tested faithfully against the SQL stand-in, so T18 becomes mandatory; check-then-use only: the object can be deleted after the row is inserted; breaks the existing fixture `verification/f19_5_4_2_event_provenance.sql:329-331`, which inserts a row without an object |
| G8-b: existence check in a guard trigger | A BEFORE INSERT trigger performs the same check | Can read Storage regardless of caller grants | Introduces the deferred guard trigger (G5) and its `service_role` and trusted-operation questions; same version coupling and check-then-use limit |
| G8-c: detect, do not prevent | Treat phantom rows, and the reverse case of orphaned Storage objects, as known residual risks (section 3.3); detect them with the reconciliation signals of section 5 | No coupling to Storage internals; no new mechanism | Phantom rows and events, and orphaned Storage objects, remain possible on the caller's own requests |
| G8-d: defer to the F20 trusted attachment operation | Resolve with the open W2 design, where upload, metadata and event can be coordinated | Addresses the root cause without pre-empting F20 | Not available in this remediation |

**Decision (project owner, 2026-12-02):** G8-c. Metadata rows without a corresponding Storage object are accepted as a temporary, documented, self-scoped residual risk; the behaviour is characterized by T24. No Storage-object existence check is added to the INSERT policy, and no RPC or guard trigger is introduced for this purpose in this remediation. G8-d, a future trusted attachment operation, is the long-term direction. This decision does not claim that the remediation eliminates all attachment-integrity weaknesses.

**Orphaned Storage objects (the reverse case).** Because the upload happens before the metadata insert and the two cannot be atomic (D272(4), C-7), a successful upload followed by a failed metadata insert leaves a Storage object with no metadata row, no count and no event. T18 showed one way this can arise on the caller's own request: the Storage server stores a normalized path for a leading or double slash, while the metadata INSERT policy, which does not normalize, rejects the unclean `file_path` (section 4.14). The production path builds clean paths and is not affected. Orphaned objects are covered by the `storage_object_without_metadata_row` signal of the existing-record assessment (section 5) and fall under G8-c and C-7; they are not addressed by this remediation.

### 4.13 Coordinated deletion of metadata rows and Storage objects

**Status:** Findings and prerequisites only. There is no production attachment-deletion workflow, and this remediation does not introduce one or implement any deletion behaviour.

**Why the two deletions are independent:**

- **Different systems.** A `request_attachments` row and its Storage object are separate records in separate systems. Rows are deleted through PostgREST in one database transaction. Objects are deleted through the Storage API, a separate service and request.
- **Nothing links them.** No foreign key links `file_path` to `storage.objects`. No trigger on either side deletes the other, and the repository defines no trigger on `storage.objects`. No application code deletes objects.
- **Deleting a row leaves the object.** The object stays in the bucket, readable under the Storage SELECT policy, with no metadata row and no further event.
- **Deleting an object leaves the row.** The row stays, still counted by F4 and still shown in request lists, and pointing at nothing. No event is written, because W2 fires only on `request_attachments`.
- **Cascades leave objects behind.** A request-cascade deletion removes rows without an event (W2 skips cascades, `20261015130000_f5_automated_data_logging.sql:138-144`) and leaves objects behind. Ordinary request deletion is prohibited for API roles (D1).

**How W2 records removal:**

- On row deletion, W2 writes one `attachment_removed` event. Its actor is `auth.uid()`, its message is `Removed <file_name>`, and its metadata holds the attachment ID, file name, size and content type (`20261015130000_f5_automated_data_logging.sql:132-159`).
- It does not modify or delete the earlier `attachment_added` event. That event must remain unchanged (D220(3)), and ordinary deletion never bypasses audit-history protection (D1, D220(5)).
- Storage object deletion writes no event.

**Partial failure** (whatever a future workflow does):

| First step succeeds | Second step fails | Resulting state | Audit state |
|---|---|---|---|
| Row deleted | Object deletion fails | Orphaned object, still readable by the uploader and staff | `attachment_removed` recorded; the object still exists |
| Object deleted | Row deletion fails | Dangling row; counts and lists show a missing file | No removal event; `attachment_added` implies the file still exists |

Approach A's DELETE policies permit an authorized uploader to delete a row and an object directly, so these partial states can already occur through direct API use, before and after this remediation, on the caller's own requests.

**Consistency concerns to address before any future deletion workflow:**

1. Order of operations, and which half is the authoritative record of removal.
2. Retry and reconciliation of a half-completed deletion, consistent with D222 (staged attachment operations recover without duplicates) and D272(4) (no implied atomicity across Storage and the database).
3. Removal evidence and its event content (D218, D219, D220, D225), including whether object-only deletion needs evidence.
4. Preservation of the original `attachment_added` event and every earlier event (D1, D2, D220).
5. Authorization of administrative deletion (U-3) and handling of records created through the defect (U-5).
6. Detection of orphaned objects and dangling rows (C-7; the section 5 signals).
7. Whether deletion belongs on the future trusted attachment operation (D309, the open W2 design).

### 4.14 Decisions after local integration verification (T18, T19)

**Status:** Decided by the project owner on 2026-12-02 after reviewing the T18 and T19 results. No policy, migration or application change follows from either decision.

**Decision 1: Storage path normalization is accepted.**

- The real Storage server (storage-api v1.96.0 in the local stack) normalizes leading slashes and repeated slashes in an object name before the Storage RLS policies are evaluated. A raw HTTP upload to `/{caller}/{request}/{file}`, `{caller}/{request}//{file}` or `{caller}//{request}/{file}` was accepted and stored as `{caller}/{request}/{file}`. A trailing slash was not normalized by the server and was rejected by the policy; `supabase-js` additionally removes empty path segments on the client side.
- The resulting object is always stored under a valid path in the caller's own request namespace, and the policy evaluates that stored name. This is **not** a cross-user bypass: the ownership, namespace and three-segment rules hold for every stored object.
- The metadata INSERT policy on `request_attachments` does not normalize and rejects the same unclean `file_path`. A direct API client that uploads with an unclean path and then inserts metadata with the same unclean path can therefore leave an orphaned Storage object in its own namespace (section 4.12). The production path builds clean paths and is not affected.
- No RLS policy change is required. T18 expectations are corrected accordingly (section 7).

**Decision 2: staff copy of readable attachments is accepted as a documented residual risk.**

- Reviewers, leadership and administrators can read attachments across requests under the retained broad staff visibility (AA-2, AA-8). T18-8a showed that a reviewer can use the Storage copy operation to create a copy of another user's readable object in the reviewer's own request namespace.
- The copy does not grant access to the original request, and destination ownership validation is not bypassed: a copy under another user's request was rejected (T18-8b), and a requester who cannot read the source cannot copy it (T18-8c).
- It creates a file-provenance concern: a document originating on one request can appear on a staff member's own request without a corresponding `attachment_added` event on the original request, and only if staff also insert metadata will W2 record it, attributed to the staff member.
- It may be revisited as part of the future trusted attachment operation under D309 (G8-d). AA-1, AA-2 and AA-8 are unchanged; no Storage policy change or RPC is introduced.

## 5. Mandatory pre-rollout assessment of existing records (G6)

**Status:** Approved constraint (G6). Required before any hosted rollout. Hosted inspection remains unauthorized until separately approved (U-6). No database is queried by this plan.

**Why AA-2 can reveal hidden rows.** Today a request owner sees only the attachment rows they uploaded; rows created by other users on their request are visible only to those users and to staff. Under the new SELECT rule, visibility follows access to the parent request, so a request owner will see every row on their request, including any created through the defect. Their attachment counts in request lists (`requests-data.ts:112-114`) will change accordingly. Under the new Storage SELECT rule, objects whose path does not match `{owner}/{request}/` may become unreadable. Both effects should be understood before rollout.

**Detection signals.** These are candidates for review, not proof of misuse:

| Signal | Possible legitimate explanations |
|---|---|
| `request_attachments.user_id` differs from the parent request's `user_id` | request ownership changed after upload (staff can change `user_id`, C-1; at commit `c00dbc1` no event records it (S33), while with the F13 audit migration a `request_updated` event records the previous and new `user_id`); historical test or seed data; owner-run maintenance |
| `file_path` not of the form `{user_id}/{request_id}/{file}` | older application versions; fixtures; owner-run maintenance |
| `attachment_added` event whose actor differs from the request owner at the time | ownership change; historical staff use of the then-permitted policy |
| Metadata row with no Storage object, or Storage object with no row | failed link after upload (C-7); deletion of one side only |
| `metadata.attachmentCount` disagrees with the number of rows | F4 suppressed an update error; legacy rows |

**Assessment rules:**

1. Classify each finding as expected, explainable or requiring review. Never assume an unusual record is malicious.
2. Preserve every historical `workflow_events` row unchanged (decision 4, D1, D2, D220).
3. Do not silently delete or rewrite `request_attachments` rows or Storage objects. Any change to an existing record requires an authorized, documented procedure under U-5, and any change affecting audit history follows D2 and D17.
4. Record the findings and decisions in a separate report.
5. Validate the detection queries first against a disposable environment seeded with synthetic examples of each signal (T21). Run them against hosted data only after separate authorization (U-6).

## 6. Verification scope and limitations

| Level | Can establish | Cannot establish |
|---|---|---|
| SQL-only disposable database (new container, all migrations, Storage stand-in) | `request_attachments` policy behaviour per role; F4 and W2 side effects; audit-history preservation, including the `attachment_removed` behaviour on row deletion; table privileges, including `anon` SELECT revocation; Storage policy *logic* against the stand-in `storage.objects` table; the phantom-row behaviour of section 4.12 for metadata; existing F19 regressions; catalog checks that `financial_requests` policies and triggers are unchanged | How the Storage API maps uploads, `upsert`, move, copy and delete onto `storage.objects`; which database role and owner columns Storage uses; whether a G8-a existence check works against real Storage; the real row-and-object partial-deletion states; signed URLs; PostgREST HTTP handling of JWTs and `Prefer` headers |
| Storage API test (newly created local Supabase stack; completed 2026-12-02 under separate authorization, section 10) | Uploads accepted only in the caller's own request namespace; server-side normalization of leading and repeated slashes; overwrite and `upsert: true` rejected; move and copy behaviour; delete rules; agreement with metadata rules; behaviour of G8-a if adopted; the row-only and object-only deletion states of section 4.13 | Hosted Storage version and configuration |
| Application integration test (local stack plus the application; completed 2026-12-02, section 10) | The submission flow still uploads and links attachments; failure warnings still surface; request-list counts behave as expected; the insert does not need SELECT on the returned row | Hosted behaviour |
| Hosted inspection (only after U-6 authorization) | Whether hosted policies, privileges and Storage configuration match the migrations; results of the pre-rollout assessment | — |

## 7. Regression tests

The original seventeen tests are kept; several are revised and five are added. Artifact names are provisional:

- a disposable verification script and runner following `verification/f19_5_4_1_disposable_db.sh`;
- a static migration test following `src/lib/workflow/security-hardening-migration.test.ts`;
- additions to `src/lib/rbac.test.ts`.

| ID | Case | Expected result | Level |
|---|---|---|---|
| T1 | Requester inserts an attachment on their own request in the correct namespace | Accepted; F4 updates own metadata; one `attachment_added` with the requester as actor | SQL |
| T2 | Requester inserts on another user's request | Rejected; no row; the victim's `metadata` unchanged (before and after comparison); no new `workflow_events` on the victim request | SQL |
| T3 to T5 | Reviewer, leadership and admin each insert on another user's request, and on their own request | Cross-user rejected with no side effects; own accepted | SQL |
| T6 | Insert with `user_id` different from the caller | Rejected | SQL |
| T7 | Insert whose `file_path` has the wrong first segment, the wrong second segment, extra or missing segments, an empty file segment, a leading or trailing slash, or an upper-case caller or request ID | Rejected (now required, G2) | SQL |
| T8 | `anon` insert | Rejected | SQL |
| T9 | Visibility: owner sees all rows on their request, including a row seeded by the owner role to simulate a pre-existing cross-user row; a former uploader who lost request access (simulated by an owner-role `user_id` change) sees none; staff see all; a requester sees no other user's rows | As stated | SQL |
| T10 | Deletion: uploader with request access deletes; request owner deletes another user's row; uploader without access deletes; reviewer and leadership delete another user's row; **admin deletes another user's row** | Only the uploader with access succeeds; admin is denied (G1) | SQL |
| T11 | Audit history on deletion: hashes of all `workflow_events` rows before and after T10 | The `attachment_added` event is unchanged; exactly one new `attachment_removed`; no other event changed; `authenticated` still cannot UPDATE or DELETE `workflow_events` | SQL |
| T12 | Existing protections: re-run `verification/f19_5_4_1_security_hardening.sql`, `verification/f19_5_4_2_event_provenance.sql` (with the planned fixture update) and the F19.2 scripts; compare `pg_policy` and `pg_trigger` for `financial_requests` before and after the new migration | All pass; no `financial_requests` policy or trigger changed; no dependency on D277 added | SQL |
| T13 | Storage policies against the stand-in: upload in own request namespace allowed; upload under another user's request, another user's folder, a non-two-folder path, a leading or trailing slash, or an upper-case caller or request ID denied; UPDATE denied; DELETE allowed only for the uploader with request access; admin delete of another user's object denied; staff read allowed. The stand-in evaluates names exactly as sent; the real Storage server normalizes leading and repeated slashes first (T18, section 4.14) | As stated | SQL |
| T14 | Privilege matrix for `request_attachments` after the migration, compared with the pre-check record, including `anon` SELECT revoked (G7) | Matches sections 4.5 and 4.11 | SQL |
| T15 | Static migration test: INSERT policy contains the ownership and namespace conditions; DELETE policies have no administrator branch; no Storage UPDATE policy for the bucket; no `app.*` setting read; no existing migration edited | Pass | Static |
| T16 | Unit: `authorizeBackendOperation` denies cross-user uploads for every role | Pass | Unit |
| T17 | Full suite: `vitest`, type check, lint | Pass | Unit/static |
| T18 (new; completed 2026-12-02) | Storage API: the migration can drop and create its policies on the real Storage-owned `storage.objects` table; own-namespace upload accepted; other-request and other-namespace uploads rejected; leading slash and repeated slashes **accepted after server-side normalization and stored under the valid caller-owned path** (Decision 1); trailing slash rejected by the policy unless removed client-side by `supabase-js`; two-segment, four-segment, invalid-request and traversal paths rejected; upper-case IDs rejected; `upsert: true` overwrite rejected; move rejected; staff copy of a readable object into their own request **accepted** (accepted residual risk, Decision 2), copy under another user's request rejected; delete rules, including after loss of request access (T28 counterpart); anonymous access denied | As stated | Storage API, separate authorization |
| T19 (new; completed 2026-12-02) | Application integration: submission with files succeeds end to end through the real UI; linked rows and counts correct; F4 and W2 effects correct; authorized reads allowed and cross-user attempts rejected | As stated | Integration |
| T20 (new) | Insert without `.select()` succeeds when SELECT would be denied on the new row's parent (for example, a former owner) | Behaviour recorded, to confirm the SELECT dependency in section 4.5 | SQL |
| T21 (new) | Pre-rollout assessment queries against synthetic seeded examples of each signal in section 5 | Each signal detected; no false certainty; nothing deleted or rewritten | SQL |
| T22 (new) | Agreement: for every case in T1 to T7 and T13, the metadata decision and the Storage decision are the same | Same outcome in both | SQL |
| T23 (new) | `anon` access after G7: SELECT on `request_attachments` fails with insufficient privilege; the authenticated request-list query with the embedded count still succeeds | As stated | SQL; T19 for the application |
| T24 (new) | Metadata without an object: the caller inserts a row for their own request without any Storage object | Under G8-c: accepted, and recorded as residual risk, together with the resulting count and `attachment_added` event. Under G8-a: rejected (requires T18) | SQL; Storage API for G8-a |
| T25 (new) | Deletion states (characterization only, no workflow): (a) row deleted, object retained; (b) object deleted (stand-in), row retained. Check events, counts and visibility in each state | (a) one `attachment_removed`, `attachment_added` unchanged, object still readable; (b) no event, row still counted | SQL; Storage API for real objects |
| T26 (new) | Privileged-role residual risk (characterization): `service_role` and owner writes are not constrained by the new policies | Recorded as residual risk (section 3.3); no assertion that they are blocked | SQL |
| T27 (added after review) | AA-4 timing (characterization): the owner uploads metadata and an object to a request that has reached `approved` through a completed final stage | Recorded: both are accepted, because AA-4 is enforced by the application flow only (U-4 unresolved); no assertion that they are blocked | SQL |
| T28 (added after review) | Storage deletion after the uploader loses access: the uploader stores an object, request ownership is reassigned, then the former owner and the new owner try to delete it | Neither can delete it; the new owner can read it and the former owner cannot | SQL (stand-in) |
| T29 (added after review) | Staff copy (characterization, policy level): a reviewer reads another user's object and creates an object with the same file name in the reviewer's own request namespace, and under the other user's request | Recorded: read and own-namespace creation are permitted by the policies; creation under the other user's request is denied (asserted). The Storage API's copy operation is not exercised | SQL (stand-in); T18 for the real copy |

## 8. Decision status

| Item | Status |
|---|---|
| Approach A (U-7) | Selected by the project owner (2026-12-02); U-7 closed |
| G1 administrator deletion removed during this remediation | Approved constraint (2026-12-02); U-3 unresolved |
| G2 namespace and ownership binding for metadata and Storage | Approved constraint (2026-12-02); object-existence binding is G8 |
| G3 overwrite and replacement disabled | Approved constraint (2026-12-02); U-4 unresolved |
| G4 least-privilege grants after pre-check | Approved constraint (2026-12-02); `anon` SELECT handled by G7 |
| G5 guard trigger | Deferred |
| G7 revoke `anon` SELECT on `request_attachments` | Approved constraint (2026-12-02); no application dependency found |
| G8 metadata rows without a Storage object | Closed (2026-12-02): G8-c selected; G8-d is the long-term direction. Orphaned Storage objects without a metadata row (section 4.12) are covered by the same residual-risk acceptance |
| Residual risks of Approach A (section 3.3) | Accepted by the project owner (2026-12-02) |
| Decision 1: Storage path normalization (section 4.14) | Accepted (2026-12-02); not a cross-user bypass; no policy change |
| Decision 2: staff copy of readable attachments (section 4.14) | Accepted as a documented residual risk (2026-12-02); may be revisited under D309 (G8-d); no policy change |
| Coordinated deletion prerequisites (section 4.13) | Deferred to any future deletion workflow; no workflow introduced |
| G6 pre-rollout assessment | Approved constraint (2026-12-02); hosted inspection unauthorized (U-6); handling of findings is U-5 |
| AA-1 to AA-8 | Approved requirements (unchanged) |
| U-1, U-2, U-3, U-4, U-5, U-6, U-8, U-10 | Unresolved |
| D277 and every other D-series decision | Unchanged; D277 approved but not implemented |

## 9. Proposed sequence

1. **Approval** of this plan, including Approach A, the G1 to G4, G6 and G7 constraints, the G8 choice, and acceptance of the residual risks in section 3.3. *Completed 2026-12-02.*
2. **Pre-check** of current grants and policies in a new disposable environment.
3. **Tests first:** add the SQL, static and unit tests; on the current schema the cross-user cases should fail, documenting the defect.
4. **Migration:** one new ordered migration (attachment policies, Storage policies, grants). No existing migration edited.
5. **Application:** the `rbac.ts` reconciliation and its unit test.
6. **Verification:** T1 to T17, T20 to T22 in a new disposable environment; T18 and T19 after separate authorization of a local Storage and application stack; `vitest`, type check and lint. Record a verification report.
7. **Documentation:** update the security finding's status and the decision record.
8. **Pre-rollout assessment (G6)**, then hosted rollout, each only after separate authorization (U-6).

**Migration-order risk:** the F19 work on this branch is not yet merged into `main`, and an earlier F19 migration had to be renumbered after F21. The new migration's timestamp must sort after every migration on both this branch and `main` at the time of implementation.

Implementation was authorized by the project owner on 2026-12-02 for local and disposable verification only. Hosted inspection, existing-record handling and deployment require separate authorization.

## 10. Implementation record (local and disposable verification, 2026-12-02)

**Status:** Implemented on branch `fix/f20-attachment-authorization` (base `origin/main` at `7662ccc`); not deployed. Hosted environments were not accessed. Updated after the read-only security review: the migration drops each new policy before creating it, so it can be reapplied; tests T27 to T29 and additional path variants were added; F13 basis notes were added to the F20 documents. T18 and T19 were then completed on a newly created local Supabase stack (2026-12-02); hosted verification has not occurred.

**Branch base.** Local `main` lacked the F19 migrations; `origin/main` (as of the last fetch) contains every F19 migration, the F13 audit migrations and the rewritten submission path, and the previous working branch's commit `c00dbc1` is its ancestor. No migration on any local or remote branch sorted after `20261119130000_f19_5_4_2_event_provenance.sql`; the new migration is `20261202120000_f20_attachment_authorization.sql`.

**Files:**

| File | Change |
|---|---|
| `supabase/migrations/20261202120000_f20_attachment_authorization.sql` | New: `request_attachments` INSERT, SELECT and DELETE policies; Storage INSERT, SELECT and DELETE policies; no UPDATE policies; grants narrowed; every policy dropped before it is created, so the migration can be reapplied |
| `src/lib/rbac.ts` | `attachments:upload_own` keeps owner scoping with no elevated override (C-3) |
| `src/lib/rbac.test.ts` | T16 |
| `src/lib/workflow/attachment-authorization-migration.test.ts` | New: T15 static checks |
| `verification/f20_attachment_authorization.sql` | New: disposable-database suite |
| `verification/f20_attachment_authorization_disposable_db.sh` | New: runner (baseline and remediated containers, catalog and F19 differential comparison, reapplication check) |
| `verification/f20_attachment_existing_record_assessment.sql` | New: read-only U-5 assessment view, validated on synthetic data only |
| `verification/f19_5_4_2_event_provenance.sql` | Fixture path updated to `{owner}/{request}/quote.pdf` |

No application source change was needed: the production path already uploads first, uses the session user and the request it created, and builds `{userId}/{requestId}/{timestamp}-{name}` with a sanitized, non-empty file name.

**Grants on `request_attachments`** (disposable database, PostgreSQL 17.11):

| Role | Before | After |
|---|---|---|
| `anon` | SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN | none |
| `authenticated` | SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN | SELECT, INSERT, DELETE |
| `service_role` | all | all (unchanged) |

**Results:**

| Level | Tests | Result |
|---|---|---|
| Disposable SQL database | T1 to T11, T13, T14, T20 to T23, T28 | Pass. Without the migration the suite fails at T2 (the defect is detected) |
| Reapplication | The F20 migration applied a second time | Pass: no error; policies, triggers and grants identical to the first application |
| Disposable SQL database, characterization | T24 to T27, T29 | Behaviour recorded: accepted residual risks (G8-c; section 4.13; section 3.3: `service_role` has BYPASSRLS and, like the owner, can still insert cross-user rows); T27: the owner can still upload to an approved request (U-4); T29: at the policy level a reviewer can read another user's object and create one in the reviewer's own request namespace, but not under the other user's request |
| Differential | T12 | `financial_requests` and `workflow_events` policies, triggers and grants identical with and without the migration; each F19 suite ends the same way with and without it |
| Static and unit | T15, T16, T17 | Pass: full `vitest` suite, `tsc --noEmit`; lint adds no new findings (the project-wide lint baseline already fails on formatting) |
| Storage API | T18 | **Completed** on a local stack (details below). 34 of 37 checks matched the original expectations; the 3 differences are Storage path normalization, accepted under Decision 1. Staff copy recorded under Decision 2 |
| Application integration | T19 | **Completed**: 10 of 10 checks as expected (details below) |
| Hosted | — | Not authorized |

**T18 and T19 environment.** Supabase CLI 3.2.0 installed into an isolated scratch prefix (not global); a separate local project `f20-t18-verify` on ports 553xx, not linked to any hosted project, using only the CLI's local demo keys; PostgreSQL 17.12, storage-api v1.96.0, GoTrue v2.198.0, PostgREST v16.5. All 20 repository migrations, including this one, applied without error; the F20 migration created its policies on the real `storage.objects`, which is owned by `supabase_storage_admin`. The existing local stack for this repository was not touched, and every resource created for the test was removed afterwards.

**T18 results (real Storage API, synthetic users):**

| Scenario | Result |
|---|---|
| Own-request upload | Accepted |
| Upload to another user's request, or into another user's namespace | Rejected (row-level security) |
| Leading slash, repeated slashes | Accepted after server-side normalization; stored under the valid caller-owned path (Decision 1); not a bypass |
| Trailing slash | Rejected by the policy on a raw HTTP request; `supabase-js` removes it client-side |
| Two-segment, four-segment, invalid-request and traversal paths; upper-case IDs | Rejected (row-level security) |
| `upsert: true` overwrite | Rejected; object unchanged |
| Move | Rejected; object unchanged |
| Reviewer copies another user's object into own request | Accepted (Decision 2) |
| Reviewer copies under another user's request; requester copies an unreadable object | Rejected |
| Reads by owner, reviewer, leadership, admin; by the new owner after reassignment | Allowed |
| Reads by another requester; by the former owner after reassignment | Denied |
| Deletes by another requester, reviewer, admin; by the former owner after reassignment; by the new owner | Not deleted |
| Delete by the uploader with request access | Deleted |
| Anonymous download, upload, list and REST read of `request_attachments` | Denied or nothing visible |

**T19 results (real application, headless browser, synthetic data):** the application was served from a copy of the working tree without any `.env` file, configured only for the local stack, with Power Automate unset (simulated mode). A request was submitted with one PDF through the real login and submit pages: the request, Storage object and metadata row were created with the requester as uploader and a `{user}/{request}/{timestamp}-{name}` path; F4 set `attachmentCount`, `verifiedAttachmentCount` and `verifiedAttachmentBytes` (1, 1, 108); W2 wrote `attachment_added` with the requester as actor, after `request_created` and before `workflow_initialized` (simulated); the first approval stage was created. The owner and a reviewer could download the file; another requester and anonymous users could not. Another requester's metadata insert on the request (the original defect), another requester's upload under it and a reviewer's metadata insert on it were all rejected. Four browser `404` responses were for `requester_status_notifications`, a table from the F11 Drizzle migration set that is not part of `supabase/migrations`; one further `404` did not reach the Supabase gateway and was not identified.

**Limitations.** These are local results against the CLI's service versions, not the hosted project. Hosted verification has not occurred (U-6); hosted Storage version, configuration, policies and grants remain unverified.

**Findings on the implementation base relevant to reviewers:**

- The existing F19.5.4 verification harness does not pass on `origin/main`, independently of this remediation: the F13 migration revokes client INSERT and `anon` SELECT on `workflow_events`, which `verification/f19_5_4_1_disposable_db.sh` (seed step) and the F19.5.4.1 and F19.5.4.2 suites still expect. Those suites stop before their attachment section, so the updated F19.5.4.2 fixture is not exercised there; the F20 suite covers that behaviour instead.
- On this base the F13 audit migration tracks `user_id` and `request_number` in W1, so a staff reassignment of request ownership is recorded as a `request_updated` event. The F20 documents' statements that no event records such a change (C-1, S33) describe commit `c00dbc1`, not this base. D277 remains approved but not implemented.
