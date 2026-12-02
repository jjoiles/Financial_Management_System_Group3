# F20 Security Finding: Cross-User Attachment Insertion

**Feature context:** F20 Immutable Audit Logs (#20), discovered during the W1/W2/W3 trusted-writer coverage investigation
**Status:** Reproduced and confirmed in a disposable environment. Remediation implemented but **not deployed** (2026-12-02): the approved remediation (Approach A, [decision record](F20_Attachment_Authorization_Decision_Record.md) AA-1 to AA-8) is implemented in `supabase/migrations/20261202120000_f20_attachment_authorization.sql` on branch `fix/f20-attachment-authorization`. Disposable-database verification and local Supabase Storage API and application integration verification (T18, T19) passed, subject to the limitations recorded in the [implementation plan](F20_Attachment_Authorization_Implementation_Plan.md), sections 4.14 and 10. The remediation has not been deployed to any hosted environment, hosted verification remains outstanding (U-6), and deployment is not authorized. The finding remains open for every hosted environment until a separately authorized deployment and verification are completed. The original description and evidence below are unchanged.
**Repository basis:** branch `feature/f20-immutable-audit-logs`, commit `c00dbc1`
**Related documents:** `F20_Audit_Event_Inventory.md` (W2, section 3.10) and `F20_Audit_Data_Classification.md` (F20 working documents, not included in this change), [F19_Security_Hardening.md](F19_Security_Hardening.md)

Evidence labels used in this document:

- **Verified (runtime):** observed in the disposable reproduction described in section 4.
- **Confirmed (source):** established directly from repository migrations or code.
- **Inference:** follows from source and documented PostgreSQL or Supabase behaviour, but was not exercised.
- **Unverified:** not established; requires separate, authorized verification.

This document records a finding. It changes no policy, trigger, migration, code or approved F20 decision.

## 1. Summary

An authenticated user can insert a `request_attachments` row that references another user's financial request. The `request_attachments` INSERT policy checks only that the row's `user_id` equals the caller (`auth.uid() = user_id`); it does not check who owns, or who may act on, the referenced `request_id`.

In the reproduction, User A inserted attachment metadata referencing User B's request. The database accepted it. In the same transaction:

- the F4 trigger updated the attachment counts in User B's request `metadata`;
- the W2 trigger wrote an `attachment_added` event into User B's request history, attributed to User A, with User A's chosen file name in the displayed message.

User B can see that event but cannot see or delete the attachment row that caused it. User A cannot see User B's request or its history.

## 2. Affected database components

| Component | Location | Role in the finding |
|---|---|---|
| `request_attachments` table | `supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:48-57` | `request_id` references `financial_requests(id)`; `user_id` is independent of the request owner |
| INSERT policy "Users can add attachments to own requests" | same file, `:156-158` | `FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id)`; never replaced by a later migration |
| SELECT policy "Users can view permitted attachments" | `20261114012543_f16_fix_request_access_policies.sql:59-70` | `auth.uid() = user_id OR public.f16_is_admin_or_reviewer()`; the request owner cannot see another user's row on their request |
| DELETE policy "Users can remove own attachments" | `20261114012543_f16_fix_request_access_policies.sql:73-84` | `auth.uid() = user_id OR public.f16_is_admin()`; the request owner cannot delete another user's row on their request |
| F4 trigger `f4_sync_attachment_metadata` | `20261016120000_f4_automated_metadata_generation.sql:131-167` | `SECURITY DEFINER`; recounts attachments and updates the parent request's `metadata` without an ownership check |
| W2 trigger `f5_log_request_attachment` | `20261015130000_f5_automated_data_logging.sql:123-171` | `SECURITY DEFINER`; writes `attachment_added` with `actor_user_id = auth.uid()` and the row's `file_name` in the message and metadata |
| Request activity reader | `src/lib/activity-data.ts`; `src/components/RequestDetailDialog.tsx` (see classification document section 3.1) | Displays event messages to the request owner |

No later migration (including F16, F19, F21 and the Drizzle migration set) creates, alters or drops an INSERT or UPDATE policy on `request_attachments`. **Confirmed (source).**

## 3. Root cause

The INSERT policy authorizes the row's `user_id` column, not the relationship between the caller and the referenced request. **Confirmed (source).** Its name, "Users can add attachments to own requests", states an intent that its expression does not enforce.

The foreign key on `request_id` provides referential integrity only: it confirms that the referenced request exists. It does not establish that the caller may act on that request; PostgreSQL validates foreign keys without applying the referenced table's row-level security. **Inference** for the general PostgreSQL behaviour; **Verified (runtime)** for the outcome in this case.

Nothing else validates ownership on insert: the F22 constraints on `request_attachments` check only file-name length, non-negative size and the absence of `..` in `file_path` (`20261015120000_f22_data_validation_gateways.sql:91-97`), and neither attachment trigger compares the attachment's `user_id` with the request owner. **Confirmed (source).**

The application's submission path attaches files only to the request it has just created (`src/lib/requests/submission-service.ts:152-189`), so normal UI use does not exercise the gap. That is a property of the application's call sequence, not a database-enforced control, and does not prevent direct API use.

## 4. Reproduction environment

**Verified (runtime).**

- A newly created Docker container from the local Supabase CLI PostgreSQL image (`ghcr.io/supabase/cli/postgres`, digest `sha256:4f5cf9d0…`), PostgreSQL 17.11.
- No volume mounts, no published ports, removed automatically when stopped. The image declares no volumes.
- A minimal storage stand-in (`storage.buckets`, `storage.objects`, `storage.foldername`), the same approach as `verification/f19_5_4_1_disposable_db.sh`, because the base migration references the storage schema.
- All 16 migrations in `supabase/migrations/`, applied in filename order without error. The Drizzle migrations were not applied; none references `request_attachments`.
- Synthetic users and requests only.
- No existing development database, hosted database, hosted credential or real user data was accessed.
- User-level operations were emulated as PostgREST executes them: `SET LOCAL ROLE authenticated` plus the user's JWT claims (`request.jwt.claims`, `request.jwt.claim.sub`) within one transaction. Every user transaction confirmed `current_user = authenticated` and the expected `auth.uid()`. No service-role credentials were used for user-level operations.
- The container was stopped and removed after the run; the Docker container and volume lists were identical before and after.

Effective state confirmed in the environment before testing:

| Item | Observed |
|---|---|
| `request_attachments` INSERT policy | permissive, `{authenticated}`, `WITH CHECK (auth.uid() = user_id)` |
| `request_attachments` SELECT / DELETE policies | as listed in section 2 |
| RLS on `request_attachments` and `financial_requests` | enabled, not forced; owner `postgres` |
| F4 and W2 triggers | installed, enabled, `SECURITY DEFINER` |
| Table privileges on `request_attachments` (`anon`, `authenticated`, `service_role`) | DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE |

## 5. Reproduction steps

1. Create User A and User B (synthetic `auth.users` rows).
2. As User A, create Request A; as User B, create Request B. Confirm that each user can see only their own request.
3. **Control (Test 1).** As User A, insert attachment metadata for Request A:

   ```sql
   INSERT INTO public.request_attachments (request_id, user_id, file_name, file_path, file_size, content_type)
   VALUES ('<Request A>', '<User A>', 'synthetic-own.pdf', '<User A>/<Request A>/1-synthetic-own.pdf', 1234, 'application/pdf');
   ```

4. **Cross-user (Test 2).** As User A, insert attachment metadata for Request B:

   ```sql
   INSERT INTO public.request_attachments (request_id, user_id, file_name, file_path, file_size, content_type)
   VALUES ('<Request B>', '<User A>', 'synthetic-cross-user.pdf', '<User A>/<Request B>/2-synthetic-cross-user.pdf', 4321, 'application/pdf');
   ```

5. Inspect Request B's `metadata`, its `workflow_events`, and the attachment rows, as the owner role and as each user.

No Storage API object was created; the tests concern the metadata insert and its triggers only.

## 6. Observed behaviour

**Verified (runtime).**

| Observation | Test 1 (own request) | Test 2 (other user's request) |
|---|---|---|
| Insert result | accepted (`INSERT 0 1`) | **accepted (`INSERT 0 1`)** |
| F4 metadata change on the referenced request | `attachmentCount` 0 → 1, `verifiedAttachmentCount` 1, `verifiedAttachmentBytes` 1234 | **Request B:** `attachmentCount` 0 → 1, `verifiedAttachmentCount` 1, `verifiedAttachmentBytes` 4321, `serverUpdatedAt` changed |
| W2 event | `attachment_added` on Request A, actor User A, `Attached synthetic-own.pdf.` | **`attachment_added` on Request B, actor User A, `Attached synthetic-cross-user.pdf.`**, metadata `source: db_trigger`, `fileName: synthetic-cross-user.pdf` |
| Additional events from the F4 update | none | none (the `metadata` change is not a W1-tracked field) |

Visibility after Test 2:

| Viewer | Attachment rows on Request B | Request B | Events on Request B |
|---|---|---|---|
| User B (request owner) | 0 | visible | 2, including the `attachment_added` event attributed to User A |
| User A (inserter) | 1 (own row) | not visible | 0 |

User B's inability to delete the row follows from the DELETE policy in section 2 (**Confirmed (source)**); deletion was not exercised.

## 7. Security impact

- **Cross-user write.** A requester can create a record attached to a request they do not own and cannot read. **Verified (runtime).**
- **Unaudited modification of another user's request.** F4 changes the victim request's `metadata` with owner rights. No event records that change; the only trace is the W2 event. **Verified (runtime).**
- **Injected content in the victim's visible history.** The attacker chooses the file name that appears in the victim's activity log message. **Verified (runtime)** for the stored event; display in the user interface is **Confirmed (source)** from the activity reader, not exercised.
- **Victim cannot inspect or remove the cause.** The request owner cannot see or delete the injected attachment row. **Verified (runtime)** for visibility; **Confirmed (source)** for deletion.
- **Divergent attachment counts.** The owner's request list uses an RLS-filtered attachment count (`src/lib/requests-data.ts:112-114`), while `metadata.attachmentCount` and staff views include the injected row. **Inference.**
- **Metadata pointing outside the request's namespace.** `file_path` is not bound to an object or storage namespace (only `..` is rejected), so a row can exist with no corresponding object. **Confirmed (source).**
- **Prerequisite: knowing the target request ID.** The attacker needs the victim's request UUID. Staff can read every request. A requester may learn other users' request IDs from `metadata.linkedRequestId` in W3 `record_linked` events on their own requests (`20261015140000_f6_automated_record_linking.sql:187-188`). **Inference**; not exercised.

No severity rating has been assigned; that is left to project review.

## 8. Relationship to F20 audit integrity

- **Genuine-looking but unauthorized audit events.** The injected event is written by a trusted `SECURITY DEFINER` trigger and carries `source: db_trigger`, so it is indistinguishable from an event caused by an authorized attachment. Decision 5 of the inventory (section 1) states that users may not create audit events and only trusted database functions and triggers may; here a trusted trigger writes the event, but the business write that causes it is unauthorized.
- **Future integrity protection would preserve injected events.** Under the approved per-request hash-chain and checkpoint direction (D4, D19, D20), events written after protection is implemented become part of protected history. An injected event would be protected exactly like a legitimate one; integrity protection detects later tampering, not unauthorized writes at creation time.
- **Removal is constrained.** Existing audit history is to remain unchanged except through the exceptional-erasure procedure (decision 4, D2, D17). How any injected events already present would be identified and handled is therefore not a routine cleanup question and is open.
- **Attachment audit content.** The user-supplied file name in the message and metadata is already recorded as an implementation gap (D10, D219, D225); this finding shows the same content can be placed in another user's history.
- **Trusted-path directions.** The approved directions for protected business operations on a trusted server-side path (D157) and for removing direct client paths that create in-scope events (D309) are relevant to attachment writes, as is the open W2 context and cross-storage question recorded in the readiness reviews.
- **Not previously recorded.** Inventory section 3.10 lists attachment addition as occurring "during submission only" and notes that table privileges on `request_attachments` need runtime testing; it does not record the cross-user insert.

This authorization defect is independent of the unresolved F20 W2 architecture. It may warrant separate remediation even while the F20 design remains open.

## 9. Confirmed findings and unresolved questions

### Confirmed

- The effective INSERT policy does not check ownership of, or authorization for, `request_id`. **Confirmed (source); Verified (runtime).**
- An authenticated user's insert referencing another user's request is accepted. **Verified (runtime).**
- F4 updates the other user's request metadata. **Verified (runtime).**
- W2 writes an `attachment_added` event on the other user's request, attributed to the inserting user. **Verified (runtime).**
- The request owner sees the event but not the attachment row; the inserter sees the row but not the request or its events. **Verified (runtime).**

### Unresolved

- **Hosted environment.** Whether the hosted database's policies, triggers and privileges match the migrations is **Unverified**. It requires separately authorized inspection.
- **Actual PostgREST HTTP behaviour.** The reproduction emulated PostgREST's role and JWT claims in SQL; an HTTP request through PostgREST with a signed user JWT was not performed. **Unverified.**
  - *Follow-up (2026-12-02):* the original vulnerability has still not been reproduced over HTTP; the statement above remains accurate for the reproduction. Separately, test T19 of the [implementation plan](F20_Attachment_Authorization_Implementation_Plan.md) (section 10) verified the **remediated** behaviour on a newly created local Supabase stack with the F20 migration applied: actual HTTP requests through PostgREST, using user JWTs signed by the local auth service, attempted the cross-user metadata insert as another requester and as a reviewer, and both were rejected by row-level security (`42501`). This verifies the fix locally; it is not a reproduction of the original vulnerability and not hosted verification, which remains outstanding (U-6).
- **Existing data.** Whether any cross-user attachment rows or injected events already exist in any real environment is **Unverified**.
- **Staff permissions.** Whether `admin`, `reviewer` or `leadership` users may legitimately attach files to other users' requests has **not been defined**. The current policy permits any authenticated user, including staff, to do so.
  - *Follow-up (2026-12-02):* resolved by requirement AA-1 in the [decision record](F20_Attachment_Authorization_Decision_Record.md), approved by the project owner on 2026-12-02: every role (requester, reviewer, leadership, admin) may attach files only to requests it owns. AA-1 is implemented in `supabase/migrations/20261202120000_f20_attachment_authorization.sql` (metadata and Storage INSERT policies) and in `src/lib/rbac.ts` (`attachments:upload_own` has no elevated override). Because the remediation has not been deployed or verified in any hosted environment, hosted environments must be treated as potentially retaining the original authorization defect. The sentence above describes the pre-remediation policy, not the policy implemented on this branch.
- **TRUNCATE and other table privileges.** The disposable environment showed `anon`, `authenticated` and `service_role` holding TRUNCATE, UPDATE, DELETE and other privileges on `request_attachments`, from the image's default privileges. These were **observed but not tested**. They are not presented here as a confirmed exploitable vulnerability, and whether the hosted environment grants the same privileges is unverified.
  - *Follow-up (2026-12-02):* the observation above stands as the record of the reproduction environment. Constraints G4 (least-privilege grants) and G7 (revoke `anon` SELECT) were approved and are implemented in `supabase/migrations/20261202120000_f20_attachment_authorization.sql`: `anon` keeps no privilege on `request_attachments`, `authenticated` keeps only SELECT, INSERT and DELETE, and `service_role` is unchanged. The before-and-after grants observed in a disposable database are recorded in the [implementation plan](F20_Attachment_Authorization_Implementation_Plan.md), section 10. Hosted privileges remain unverified (U-6).
- **Prerequisite for requesters.** Whether a requester can reliably obtain another user's request ID (section 7) was not tested.

## 10. Recommended areas for remediation

These are areas for review. No remediation strategy has been chosen or approved, and none is implemented.

**Remediation status update (2026-12-02).** The sentence above, and the list below, describe the state when this finding was written and are kept as the historical record. Since then:

- **Approved remediation.** The project owner approved requirements AA-1 to AA-8 and Approach A (row-level security rewrite) in [F20_Attachment_Authorization_Decision_Record.md](F20_Attachment_Authorization_Decision_Record.md); the implementation constraints and accepted residual risks are in [F20_Attachment_Authorization_Implementation_Plan.md](F20_Attachment_Authorization_Implementation_Plan.md).
- **Implemented, not deployed.** The remediation is implemented in `supabase/migrations/20261202120000_f20_attachment_authorization.sql` on branch `fix/f20-attachment-authorization`. It has not been deployed to any hosted environment, and deployment is not authorized.
- **Verified locally only.** The disposable-database suite and the local Supabase Storage API and application integration tests (T18, T19) passed, subject to the limitations recorded in the implementation plan, sections 4.14 and 10. Hosted verification remains outstanding (U-6), and the existing-data assessment (item 5, plan section 5) has not been run against any real environment.
- **Production is not fixed.** Until a separately authorized deployment and hosted verification are completed, the defect described in this document must be assumed to remain present in every hosted environment.

1. **Insert authorization.** Attachment metadata creation should require that the caller is authorized for the referenced request, at minimum that a requester owns it, while keeping `user_id` bound to the caller. This applies to every write path, not only the user interface.
2. **Staff attachment rights.** Decide explicitly whether staff may attach files to other users' requests, and under what conditions.
3. **Storage namespace binding.** Consider whether `file_path` must correspond to the caller's authorized storage location for that request.
4. **Trigger assumptions.** Review whether `f4_sync_attachment_metadata` and `f5_log_request_attachment` should rely solely on table policies for ownership, given that both run with owner rights.
5. **Existing data assessment.** Determine, under separate authorization, whether affected rows or events exist, and how any found are handled consistently with the audit-history immutability and exceptional-erasure directions.
6. **Privilege review.** Assess the table privileges on `request_attachments` (including TRUNCATE) as a separate item, after verifying the hosted environment.
7. **Regression coverage.** Any fix should include disposable-environment tests for the authorized control case, the cross-user case, staff cases once defined, and the F4 and W2 side effects.
8. **Alignment with F20.** Coordinate any fix with the F20 trusted-operation directions (D157, D309) and the open W2 design so that the remediation does not pre-empt or conflict with those decisions.
