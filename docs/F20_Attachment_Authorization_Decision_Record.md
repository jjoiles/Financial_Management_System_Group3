# F20 Attachment Authorization Decision Record

**Feature context:** F20 Immutable Audit Logs (#20); remediation planning for the cross-user attachment insertion defect
**Status:** Requirements AA-1 to AA-8 approved by the project owner on 2026-12-02, subject to the qualifications recorded in each item. U-7 closed on 2026-12-02: Approach A selected. Implementation of Approach A is authorized for local and disposable verification under the [implementation plan](F20_Attachment_Authorization_Implementation_Plan.md); hosted inspection and deployment are not authorized (U-6).
**Repository basis:** branch `feature/f20-immutable-audit-logs`, commit `c00dbc1`
**Related documents:**

- [F20_Security_Finding_Cross_User_Attachment_Insert.md](F20_Security_Finding_Cross_User_Attachment_Insert.md) (the reproduced defect)
- `F20_Audit_Event_Inventory.md` (approved F20 decisions, section 8.1; F20 working document, not included in this change)
- `F20_Audit_Data_Classification.md` (F20 working document, not included in this change)
- [F21_RBAC_Role_Permission_Matrix.md](F21_RBAC_Role_Permission_Matrix.md) (F21.1.2 permission matrix)

## Status categories

Every item in this record carries exactly one of these statuses:

- **Existing approved project decision:** already approved in the F20 decision record (section 8.1 of the inventory) or documented as current project behaviour in the F21 permission matrix. This record cites these items and does not change them.
- **Approved attachment requirement (AA-series):** a requirement in this record approved by the project owner. AA-series approvals are separate from the F20 D-series decisions and the F21 matrix; they do not amend, reinterpret or extend any D-series decision. An approved AA requirement authorizes no implementation.
- **Proposed recommendation:** recommended for the attachment remediation, pending project-owner approval. A proposed recommendation is not an approved decision and authorizes no implementation.
- **Unresolved project-owner decision:** a question that must be answered by the project owner before the affected part of the remediation can be designed.
- **Deferred implementation consideration:** a technical issue to be addressed when a remediation mechanism is designed. It records a constraint, not a solution.

The identifiers `AA-1`, `AA-2` and so on are local to this record. They are not F20 D-series decisions and do not extend the D-series numbering. This remains true after approval: an approved AA requirement is not a D-series decision.

## 1. Context

The reproduced defect (see the security finding) is that the effective `request_attachments` INSERT policy, `WITH CHECK (auth.uid() = user_id)` (`supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:156-158`), does not verify that the caller owns or is authorized for the referenced `request_id`. A cross-user insert was accepted in a disposable environment; the F4 trigger updated the other user's request metadata, and the W2 trigger wrote an `attachment_added` event into the other user's history, attributed to the inserting user.

The documented project intent already restricts uploads to the caller's own requests:

- the F21 permission matrix grants `attachments:upload_own` ("Upload attachment to own request") to every role (`docs/F21_RBAC_Role_Permission_Matrix.md:30`);
- `authorizeFinancialRecordAndFileAccess` in upload mode denies uploads to another user's request (`src/lib/rbac.ts:628-636`), and its unit test asserts that a reviewer cannot upload into a requester's request (`src/lib/rbac.test.ts:369-392`).

That helper is not called from production application code, and the database does not enforce the same rule.

## 2. Existing approved project decisions relevant to this record

These are cited, not restated or revised. Section numbers refer to the inventory document unless noted.

| Reference | Status | Relevance |
|---|---|---|
| F21.1.2 matrix, `attachments:upload_own`, `attachments:read_own`, `attachments:read_all` | Existing documented project behaviour | Uploads to own requests for every role; reviewers, leadership and admins read attachments across requests |
| Decision 5 (inventory section 1) | Existing approved project decision | Users may not create audit events; only trusted database functions and triggers may |
| D1, D2 | Existing approved project decisions | Ordinary request deletion is prohibited once audit history exists; erasure only through the exceptional-erasure procedure |
| D15, D144 | Existing approved project decisions | Preserve the existing audit-event read model, including staff cross-request access; access enforced server-side |
| D19 | Existing approved project decision | Per-request event sequencing under the parent `financial_requests` row lock; W2 must acquire the parent-request lock |
| D157 | Existing approved project decision | Protected business operations use a trusted server-side operation path; browser clients do not write protected request fields directly |
| D218, D220, D221, D222 | Existing approved project decisions | Attachment operations are classified individually; attachment removal and cascades never erase audit history (D220); attachment erasure follows the exceptional-erasure procedure (D221); staged attachment operations recover without duplicates (D222) |
| D219, D225 | Existing approved project decisions | Attachment audit evidence is minimized; original file names, file paths and unnecessary attachment metadata are not stored in general-purpose audit events; metadata follows explicit allowlists |
| D272 | Existing approved project decision | Attachments are separate child operations; no implied atomicity between storage and database operations |
| D277 | Existing approved project decision | Identity and bookkeeping columns of `financial_requests`, including `user_id`, are immutable to ordinary client updates |
| D278 | Existing approved project decision | No unrestricted direct client UPDATE path on `financial_requests` |
| D279 | Existing approved project decision | `financial_requests.metadata` is system-controlled; only authorized trusted operations or system-managed triggers change it, limited to the keys they manage |
| D283 | Existing approved project decision | Request-detail editing is limited to before workflow initialization |
| D309 | Existing approved project decision | New in-scope audit events are not created through direct client write paths that cannot establish trusted operation identity; attachment changes eventually use trusted entry points or another explicitly approved architecture |
| D328 | Existing approved project decision | Leaves open whether a reviewer must belong to the stage's queue |
| D340 | Existing approved project decision | Its trusted transaction context covers W1 and W3 consumers; which other writers become context entries is left open (D340(12)); W2 is not named |

**Open W2 design question.** The question of how W2 attachment events receive trusted operation identity, given that the storage upload and the metadata insert cross a storage/API boundary, remains open under D272(6), D309(6) and D340(12) (FU63, FU64, FU70). The F20 implementation-readiness review tracked it under the informal label "OD2a"; that label is not a repository decision identifier. This record does not resolve the question.

## 3. Approved attachment authorization requirements

### AA-1 Attachment uploads: own requests only

**Status:** Approved attachment requirement (project owner, 2026-12-02).

All roles may attach files only to requests they own.

| Role | Own requests | Other users' requests |
|---|---|---|
| Requester | Allowed | Denied |
| Reviewer | Allowed | Denied |
| Leadership | Allowed | Denied |
| Admin | Allowed | Denied |

This matches the existing F21.1.2 matrix and the `rbac.ts` authorization tests. The requirement is that the database, not only the application, enforces it, and that the attachment row's `user_id` remains bound to the authenticated caller.

### AA-2 Attachment visibility

**Status:** Approved attachment requirement (project owner, 2026-12-02): attachment visibility follows authorization to view the parent request. The future scope of reviewer visibility remains unresolved (U-2); current broad staff visibility is retained during this remediation (AA-8).

- Requesters may view attachments on their own requests.
- Reviewers may view attachments on requests they are authorized to review.
- Leadership and admins may view attachments according to their established request-access permissions.
- Uploading an attachment must not independently grant access to its parent request.

Current behaviour, for comparison: the effective SELECT policy allows a user to read their own attachment rows and allows `admin`, `reviewer` and `leadership` to read all rows (`supabase/migrations/20261114012543_f16_fix_request_access_policies.sql:59-70`). Two consequences follow:

- a request owner cannot see an attachment row on their own request that another user created;
- the uploader of a row can read it regardless of whether they can read the parent request. This matters for rows created through the defect and for requests whose `user_id` has since been changed (see C-1).

This record does not narrow staff read access. Whether "requests they are authorized to review" means the current cross-request reviewer access or a narrower, assignment-based scope is unresolved (U-2).

The role-based matrix and the uploader, request-owner, staff and administrator scenarios are set out in AA-8.

### AA-3 Attachment deletion

**Status:** Approved attachment requirement (project owner, 2026-12-02) for uploader deletion and for the rule that request ownership alone does not grant deletion rights over another user's attachment. Administrative deletion remains unresolved (U-3).

- **Uploader deletion is tied to request access.** An uploader may delete their attachment only while they remain authorized to access the parent request. If they lose access to the parent request, they also lose ordinary uploader deletion rights. Uploader identity alone does not grant permanent deletion rights. (Approved; closes U-9.)
- **Exceptional cases go to a separately defined administrative rule.** An administrator may handle exceptional deletion cases only under a separately defined authorization rule, which is not yet defined (U-3). Administrator status alone does not authorize unrestricted deletion, and the ability to view an attachment does not by itself authorize deleting it. (Approved principle; the administrative rule itself is unresolved, U-3.)
- Request ownership alone does not automatically grant deletion rights over another user's attachment.

**Comparison with current behaviour.** The current DELETE policy (`auth.uid() = user_id OR public.f16_is_admin()`, `20261114012543_f16_fix_request_access_policies.sql:73-84`) lets an uploader delete their rows regardless of request access and lets any administrator delete any row. The approved rule is narrower on both points. **Current observation**; the current policy is not the approved future rule.

**Interaction with audit-history immutability.** Attachment deletion must not silently erase audit history. Under D220, removing an attachment does not delete or rewrite prior general-purpose audit events, removal evidence is durably recorded where removal is an in-scope operation, and a parent-record cascade is not authorization to delete audit history; under D1 and D2, ordinary deletion never bypasses audit-history protection, and erasure follows only the exceptional-erasure procedure (D17, D221). Deleting an attachment row therefore does not remove the `attachment_added` event, and any event created through the defect cannot be removed by ordinary attachment deletion (see U-5).

Currently, deleting a `request_attachments` row does not delete the storage object, and the storage DELETE policy is separate (uploader's top-level folder, or admin; base migration `:218-223`). **Current observation.**

Deletion scenarios and their audit-history consequences are set out in AA-8.

### AA-4 Upload timing

**Status:** Approved attachment requirement (project owner, 2026-12-02). Whether the rule must also be enforced at the database level remains unresolved (U-4).

Preserve the existing initial-submission-only workflow. The only application path that creates attachments is the request submission flow (`src/lib/requests/submission-service.ts:152-189`); there is no post-submission upload, replacement or staff attachment workflow in the application. This remediation does not introduce post-submission uploads.

### AA-5 Remediation approach

**Status:** Approved attachment requirement (project owner, 2026-12-02).

Treat the cross-user attachment vulnerability as a standalone security defect, coordinated with, but not blocked by, F20's trusted-writer architecture. The remediation should eventually address:

- database-level authorization;
- application authorization helpers;
- storage authorization;
- regression testing;
- F20 audit-event integrity.

This record does not redesign the audit architecture. A remediation must not contradict D157, D219, D225, D277, D279 or D309, and must not pre-empt the open W2 design question; where a remediation would require a choice that belongs to that question, the choice is escalated rather than made implicitly.

### AA-6 Hosted environment

**Status:** Approved attachment requirement (project owner, 2026-12-02).

Hosted database inspection is not authorized. Local investigation and disposable-environment verification precede any separately authorized hosted inspection. This includes verification of hosted policies and privileges, an actual PostgREST HTTP test, and any assessment of existing data.

### AA-7 D277 coordination

**Status:** Approved attachment requirement (project owner, 2026-12-02). D277's approved requirements are unchanged.

Coordinate the attachment remediation with the approved D277 identity-column protection. D277 remains its own architectural decision and implementation concern; the attachment remediation neither implements nor replaces it. The dependency is that ownership-based attachment rules rely on `financial_requests.user_id`, which D277 makes immutable to ordinary clients but which can currently be changed by staff (C-1).

### AA-8 Role-based attachment authorization matrix and scenarios

**Status:** Approved attachment requirement (project owner, 2026-12-02): the role-based visibility and deletion principles are adopted, and current broad staff visibility is retained during this remediation. Dependencies on unresolved items remain as stated per cell and per scenario. This section clarifies AA-1 to AA-3; it does not replace them.

#### AA-8.1 Current behaviour (observation, not a requirement)

The following describes the effective policies today. It is recorded for comparison only and is not proposed as a future requirement.

| Role | Insert a row | Read rows | Delete rows |
|---|---|---|---|
| Requester | any request, if the row's `user_id` is the caller (the defect) | rows they uploaded | rows they uploaded |
| Reviewer | same as requester | all rows | rows they uploaded |
| Leadership | same as requester | all rows | rows they uploaded |
| Admin | same as requester | all rows | all rows |

Sources: INSERT base migration `:156-158`; SELECT `20261114012543_f16_fix_request_access_policies.sql:59-70` (`auth.uid() = user_id OR public.f16_is_admin_or_reviewer()`, which covers `admin`, `reviewer` and `leadership`); DELETE `:73-84` (`auth.uid() = user_id OR public.f16_is_admin()`). Under these policies the owner of a request does not necessarily see an attachment row on that request: a row created by another user is visible to its uploader and to staff, not to the request owner. **Current observation; Verified (runtime)** for the cross-user case in the security finding.

#### AA-8.2 Approved authorization matrix

| Role | Upload | View | Delete | Dependencies |
|---|---|---|---|---|
| Requester | Own requests | Own requests | Own uploaded attachments, only while authorized to access the parent request | Delete: AA-3 |
| Reviewer | Own requests | Requests they are authorized to review | Own uploaded attachments, only while authorized to access the parent request | View: U-2 and D328; delete: AA-3 |
| Leadership | Own requests | Requests they are authorized to view | Own uploaded attachments, only while authorized to access the parent request | View: U-8; delete: AA-3 |
| Admin | Own requests | Requests they are authorized to view | Own uploaded attachments on the same terms as other uploaders; any other deletion only under a separately defined administrative rule, not yet defined | Delete: U-3 |

**Status:** Approved attachment requirement (AA-8). Two principles underlie it and are adopted:

- **View follows request access.** Whether a user may view an attachment is determined by whether they may view the parent request under the applicable request-access rules, not by who uploaded the attachment. This follows from AA-2 ("uploading an attachment must not independently grant access to its parent request").
- **Delete follows the uploader while request access lasts; exceptional deletion follows a separate administrative rule.** Ordinary deletion rights belong to the uploader only while they remain authorized to access the parent request. Any other deletion, including deletion of another user's attachment, is possible only under a separately defined administrative rule (U-3). Request ownership alone does not grant deletion of another user's attachment, and visibility alone does not grant deletion (AA-3).

The matrix proposes no change to any role's request-access permissions. "Requests they are authorized to view" for leadership and admins means their established request access, which today is cross-request (D15, D144 for audit events; F21.1.2 `requests:read_all` and `attachments:read_all`).

**Visibility preserved during this remediation.** The current broad request visibility of reviewers, leadership and administrators remains unchanged during this remediation. Any future queue-based restriction (U-2, D328) or difference between reviewer and leadership access (U-8) requires a separate decision.

#### AA-8.3 Actors distinguished

| Actor | View | Delete | Status |
|---|---|---|---|
| Attachment uploader | Only while they may view the parent request | Their own attachment, only while they remain authorized to access the parent request (AA-3) | Approved (AA-8) |
| Owner of the parent request | All attachments on their request | Only attachments they uploaded | Approved (AA-8) |
| Staff authorized to view the request | Attachments on requests they may view (current broad visibility unchanged; reviewer scope: U-2) | Only attachments they uploaded, while authorized to access the parent request | Approved (AA-8) |
| Administrator | Attachments on requests they may view (currently all requests) | Their own uploads on the same terms as other uploaders; any other deletion only under a separately defined administrative rule. Viewing does not imply deletion | Approved (AA-8) for view and own uploads; administrative deletion unresolved (U-3) |

Under AA-1, the uploader of a new attachment is always the owner of the parent request at the time of upload. The uploader and the request owner therefore differ only for rows created through the defect (U-5), for rows created before any remediation, or after a change of request ownership (C-1, U-10).

#### AA-8.4 Scenarios

| # | Question | Current behaviour (observation) | Approved answer | Status |
|---|---|---|---|---|
| 1 | Can a request owner view an attachment uploaded by another authorized user? | No. The owner sees only rows they uploaded. | Yes: visibility follows access to the parent request. Under AA-1 such attachments arise only from the defect, pre-remediation rows or an ownership change. How rows created through the defect are presented is part of U-5. | Approved (AA-8); defect-created rows unresolved (U-5) |
| 2 | Can an uploader view their attachment after losing access to the parent request? | Yes. The SELECT policy grants uploaders their own rows regardless of request access. | No: uploading does not independently grant access (AA-2). The uploader also loses ordinary deletion rights over that attachment (AA-3). | Approved (AA-8) |
| 3 | Can a reviewer view attachments on every request, or only assigned requests? | Every request. | Current broad visibility remains unchanged during this remediation. Whether reviewer access should later be restricted to assigned requests depends on queue membership, which D328 leaves open, and requires a separate decision. | Unresolved project-owner decision (U-2); no narrowing approved |
| 4 | Should leadership have the same attachment visibility as reviewers? | Yes, both read all rows. | Current broad visibility remains unchanged for both during this remediation. Leadership visibility follows leadership's established request access. Any future difference between reviewer and leadership access requires a separate decision. | Approved (AA-8) for the principle; any difference unresolved (U-8) |
| 5 | Should administrators have unrestricted attachment visibility? | Yes, admins read all rows. | Admin visibility follows admin request access, which is currently cross-request. No separate attachment-specific visibility bypass is approved. | Approved (AA-8) |
| 6 | Can an administrator delete another user's attachment? | Yes, any row. | Not decided. Administrator visibility does not by itself authorize deletion. Whether administrators may delete another user's attachment, in which circumstances, and how such a deletion is recorded are open under U-3. AA-3 establishes only that any such deletion follows a separately defined authorization rule. | Unresolved project-owner decision (U-3) |
| 7 | Can the parent request owner delete an attachment uploaded by another user? | No. | No: request ownership alone does not grant deletion (AA-3). Such an attachment can be removed only by its uploader while they remain authorized to access the request, or under the separately defined administrative rule (U-3). For defect-created rows the uploader is not authorized for the request, so the victim has no self-service removal path; see U-5. | Approved (AA-8); administrative path unresolved (U-3); defect-created rows unresolved (U-5) |
| 8 | What happens to attachment access when request ownership changes? | Staff can change `financial_requests.user_id`; attachment rows keep their `user_id`. The previous owner keeps visibility of and deletion rights over rows they uploaded; the new owner does not see them unless they are staff. At commit `c00dbc1` no event records the change (C-1, S33); where the F13 audit migration (`20261115190000_f13_audit_event_recording.sql`, present on `origin/main`) is applied, W1 records it as a `request_updated` event with the previous and new `user_id`. | Visibility follows the new request access: the new owner can view the attachments, and the previous owner loses visibility unless otherwise authorized. If the previous owner loses access to the request, they also lose ordinary deletion rights over attachments they uploaded (AA-3); any remaining deletion need falls under the administrative rule (U-3). Whether ownership transfer is a supported operation at all is not decided (U-10); D277 makes `user_id` immutable to ordinary clients and permits changes only through designated trusted operations. | Approved (AA-8) for visibility and deletion (U-9 closed by AA-3); U-10 unresolved; D277 existing approved project decision |

#### AA-8.5 Audit-history considerations

**Status:** Existing approved project decisions, applied; no new rule.

- **Deletion does not erase the audit event.** Removing an attachment row must not delete or rewrite its earlier `attachment_added` event (D220(3)); where removal is an in-scope operation, its own removal evidence is durably recorded (D220(2)). The current W2 trigger writes `attachment_removed` on deletion and leaves earlier events in place (`20261015130000_f5_automated_data_logging.sql:146-159`). **Existing approved project decision** for the requirement; **current observation** for the trigger behaviour.
- **Historical events stay consistent with immutability.** Ordinary deletion of an attachment or request never bypasses audit-history protection (D1, D220(5)); a parent-record cascade is not authorization to delete history (D220(4)); erasure happens only through the exceptional-erasure procedure (D2, D17, D221). **Existing approved project decisions.**
- **Attachment visibility does not change event visibility.** The AA-8 rules govern `request_attachments` rows. They do not change who may read `workflow_events`, which remains governed by D15 and D144: for example, a request owner continues to see `attachment_added` events on their request even where they cannot see the underlying row today. **Existing approved project decisions.**
- **Event content stays minimized.** Removal and addition events follow D219 and D225; no new attachment detail is added to events by this record. **Existing approved project decisions.**
- **Recording of administrative deletion is unresolved.** How an administrative deletion is recorded, including any reason or authorization reference, while earlier events remain unchanged, and whether a given case is ordinary removal or exceptional erasure, is part of U-3. **Unresolved project-owner decision.**
- **Exceptional handling of existing unauthorized records is unresolved.** Whether rows or events created through the defect exist, and how they would be identified, presented, retained or handled, is not decided (U-5). Any handling that would alter or remove audit events is subject to D2 and D17. **Unresolved project-owner decision.**
- **Storage objects are separate.** Deleting a row does not delete the storage object, and deleting a storage object writes no event (C-7, base migration `:218-223`). How object deletion relates to row deletion is not decided here. **Deferred implementation consideration.**

## 4. Unresolved project-owner decisions

U-7 is closed by the project owner's selection of Approach A, and U-9 is closed by approved AA-3; both remain in the table for traceability. All other items remain unresolved.

| ID | Question | Why it matters | Current state |
|---|---|---|---|
| U-1 | Leadership request updates | The F21 matrix denies leadership `requests:update_own_pending` (`docs/F21_RBAC_Role_Permission_Matrix.md:28`; `src/lib/rbac.ts:82-96`), while the database UPDATE policy permits leadership to update any request through `public.f16_is_admin_or_reviewer()` (`20261114012543_f16_fix_request_access_policies.sql:35-51`) | Left unresolved. Neither behaviour is changed by this record |
| U-2 | Meaning of "requests they are authorized to review" (AA-2) | Every reviewer can currently read every request and its attachments, and D328 leaves queue membership open. A narrower, assignment-based scope would change the F21 matrix (`attachments:read_all`) and current behaviour | Unresolved. Current broad reviewer visibility remains unchanged during this remediation; any queue-based restriction requires a separate decision |
| U-3 | Administrator deletion (AA-3; AA-8.4, scenario 6). Four distinct parts: (a) administrator ability to view an attachment, which follows request access (AA-8.2) and does not by itself authorize deletion; (b) whether administrators may delete an attachment they did not upload at all; (c) the circumstances that authorize such a deletion, including any required reason, approval or request state, and who may grant that authorization; (d) how the deletion is recorded, including removal evidence and any reason or authorization reference, while earlier events stay unchanged (D220), and whether a given case is ordinary removal or falls under exceptional erasure (D2, D17, D221) | The current DELETE policy lets any administrator delete any row; this record does not treat administrator status as authorization for unrestricted deletion. The answer also determines the removal path for attachments whose uploader has lost request access (AA-3) and is relevant to U-5 | Unresolved |
| U-4 | Whether the database should enforce the initial-submission-only rule, or only the application | Direct API inserts are currently possible at any time; the security property in AA-1 does not by itself restrict timing | Unresolved |
| U-5 | Handling of any attachment rows or `attachment_added` events already created through the defect | Audit events cannot be removed by ordinary deletion (D1, D2, D220); whether any exist is unknown and requires separately authorized inspection | Unresolved |
| U-6 | Authorization for hosted inspection (AA-6) | Required to confirm whether the hosted environment matches the migrations | Not authorized |
| U-7 | Remediation mechanism | Database policy change, trusted operation, or a combination; each interacts differently with D157, D309 and the open W2 design question | **Closed** (project owner, 2026-12-02): Approach A selected: rewrite the `request_attachments` and Storage RLS policies; no RPC-based upload architecture; guard trigger deferred; existing broad staff visibility preserved. Metadata rows without a Storage object are accepted as a temporary, documented residual risk (implementation plan G8-c), with a future trusted attachment operation (G8-d) as the long-term direction. Retained for traceability |
| U-8 | Whether leadership attachment visibility must remain equal to reviewer visibility (AA-8.4, scenario 4) | Only matters if reviewer visibility is narrowed under U-2; leadership request access is otherwise unchanged | Unresolved. Reviewer and leadership visibility both remain unchanged during this remediation; any difference requires a separate decision |
| U-9 | Whether an uploader keeps the right to delete their attachment after losing access to the parent request (AA-8.4, scenarios 2 and 8) | Determines whether uploader identity alone grants lasting deletion rights | **Closed** by approved AA-3 (project owner, 2026-12-02): ordinary uploader deletion ends when access to the parent request ends, and exceptional cases fall under the administrative rule (U-3). Retained for traceability |
| U-10 | Whether transfer of request ownership is a supported operation, and if so its trusted path and its effect on attachments (AA-8.4, scenario 8) | Staff can currently change `user_id` directly (C-1); D277 permits changes only through designated trusted operations but does not decide whether an ownership-transfer operation exists | Unresolved; D277 unchanged |

## 5. Deferred implementation considerations

These record constraints for the implementation phase. They do not select a mechanism.

| ID | Consideration | Evidence |
|---|---|---|
| C-1 | `financial_requests.user_id` can currently be reassigned by staff. The staff branch of the UPDATE policy's `WITH CHECK` does not bind `user_id`, and no guard prevents the change. At commit `c00dbc1` no W1 event records it (S33); where the F13 audit migration (`20261115190000_f13_audit_event_recording.sql`, present on `origin/main`) is applied, W1 records `user_id` and `request_number` changes as `request_updated` events with their previous and new values, but still no guard prevents the change. Ownership-based attachment rules depend on this column (AA-7, D277). | `20261114012543_f16_fix_request_access_policies.sql:35-51`; inventory section 3.9, S33 |
| C-2 | The application authorization helper for attachment uploads, `authorizeFinancialRecordAndFileAccess`, is not used in production application code; it is called only from unit tests. | `src/lib/rbac.ts:597-651`; `src/lib/rbac.test.ts:342-393` |
| C-3 | Within `rbac.ts`, `authorizeBackendOperation` lets `attachments:read_all` override owner scoping for `attachments:upload_own`, which is less strict than the upload mode of `authorizeFinancialRecordAndFileAccess`. Any reuse of these helpers must reconcile the two. **Addressed by this remediation:** `attachments:upload_own` no longer has an elevated override in `authorizeBackendOperation`, so both helpers deny uploads to another user's request for every role (implementation plan, section 10). | `src/lib/rbac.ts:517-521, 568-583, 628-636` |
| C-4 | The database INSERT policy does not verify ownership or authorization of `request_id`. The foreign key confirms only that the request exists. | base migration `:48-57`, `:156-158` |
| C-5 | Storage policies check only the uploader's top-level folder (`storage.foldername(name)[1] = auth.uid()`), not the request ID segment; `request_attachments.file_path` is constrained only against `..`. | base migration `:200-223`; `20261015120000_f22_data_validation_gateways.sql:91-97` |
| C-6 | F4 (`f4_sync_attachment_metadata`) and W2 (`f5_log_request_attachment`) execute as `SECURITY DEFINER` and assume that upstream authorization has already been enforced. F4 writes the parent request's `metadata` (relevant to D279) and suppresses `check_violation` and `raise_exception` errors; W2 copies the user-supplied file name into the event (D219, D225) and does not take the parent-request lock (D19). | `20261016120000_f4_automated_metadata_generation.sql:131-167`; `20261015130000_f5_automated_data_logging.sql:123-171` |
| C-7 | Storage uploads happen before attachment metadata insertion, so a failed metadata insert can leave an orphaned storage object with no row or event. Storage and database operations cannot be made one atomic transaction (D272(4)). | `src/lib/requests/submission-service.ts:161-188` |
| C-8 | Regression coverage does not exist for cross-user inserts, per-role staff inserts, the attachment SELECT and DELETE matrices, storage-path binding, F4 and W2 side effects on another user's request, or table privileges on `request_attachments`. Database tests run only in newly created disposable environments. | inventory D145(6); `verification/f19_5_4_2_event_provenance.sql:328-335` (owner path only) |
| C-9 | The disposable environment showed `anon`, `authenticated` and `service_role` holding broad table privileges on `request_attachments`, including TRUNCATE. These were observed, not tested, and the hosted state is unverified. | security finding, sections 4 and 9 |

## 6. Summary of statuses

| Item | Status |
|---|---|
| F21.1.2 attachment permissions; decision 5; D1, D2, D15, D19, D144, D157, D218 to D222, D225, D272, D277 to D279, D283, D309, D328, D340 | Existing approved project decisions (cited, unchanged) |
| AA-1 uploads to own requests only | Approved attachment requirement |
| AA-2 attachment visibility | Approved attachment requirement (future reviewer scope unresolved, U-2) |
| AA-3 attachment deletion | Approved attachment requirement: uploader deletion only while authorized to access the parent request (closes U-9); administrative deletion unresolved (U-3) |
| AA-4 initial-submission-only uploads | Approved attachment requirement (database-level enforcement unresolved, U-4) |
| AA-5 focused security remediation coordinated with F20 | Approved attachment requirement |
| AA-6 local and disposable verification before hosted inspection | Approved attachment requirement |
| AA-7 coordination with D277 | Approved attachment requirement (D277 unchanged) |
| AA-8.1 current behaviour matrix | Current observation (not a requirement) |
| AA-8.2 role-based authorization matrix, AA-8.3 actors, AA-8.4 scenario answers | Approved attachment requirement (AA-8; dependencies on U-2, U-3, U-5, U-8, U-10 stated per item; deletion entries follow AA-3) |
| Reviewer, leadership and administrator visibility during this remediation | Approved (AA-8): current broad request visibility unchanged; any queue-based restriction or reviewer and leadership difference requires a separate decision (U-2, U-8) |
| AA-8.5 audit-history considerations | Existing approved project decisions applied (D1, D2, D15, D17, D144, D219 to D221, D225); recording of administrative deletion unresolved (U-3); defect-created records unresolved (U-5); storage-object deletion deferred (C-7) |
| U-1 to U-6, U-8, U-10 | Unresolved project-owner decisions |
| U-7 | Closed: Approach A selected (project owner, 2026-12-02) |
| U-9 | Closed by approved AA-3 |
| C-1 to C-9 | Deferred implementation considerations |
| Open W2 design question (D272(6), D309(6), D340(12)) | Unresolved; not addressed by this record |

Approval of the AA requirements in this record does not by itself authorize implementation. Implementation was separately authorized by the project owner on 2026-12-02 for local and disposable verification only; hosted inspection and deployment remain unauthorized (U-6). The implementation plan and its implementation record are in [F20_Attachment_Authorization_Implementation_Plan.md](F20_Attachment_Authorization_Implementation_Plan.md), section 10.
