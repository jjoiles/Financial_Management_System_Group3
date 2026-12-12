# F20 Event Ordering Design (FU64-4A)

**Status:** Design proposal for review. Apart from the owner decisions recorded below, it approves nothing, and it authorizes no implementation, migration, verification or database access. FU64-4A implementation authorization and D145(1) remain separate. It changes no decision (D1 to D340) or follow-up (FU1 to FU71).
**Recorded owner decisions:** U15, bounded caller-level retry for deadlocks (2026-12-03; sections 9 and 12); U19, operation identity across retries, including the W5 boundary (2026-12-03; sections 6.2, 6.3 and 12, and a note in inventory section 8.4); U21a, retry jitter (2026-12-03; sections 9 and 12); U22, ordinary edits write `department` only when it changes (2026-12-03; sections 9 and 12); U23, canonical ordering of W3 link-pair inserts as a supplementary deadlock mitigation (2026-12-03; sections 9, 11 and 12); U4, deterministic ordering of staged `record_linked` events (2026-12-03; sections 5.4, 11 and 12); U2, W1 and W3 fail closed without a trusted context, option (ii) (2026-12-03; sections 5.3, 8.6, 12 and 13); U5: part A, request creation, decided (2026-12-03), and part B, ordinary-edit event ordering, decided (2026-12-04) (sections 5.4, 12 and 13); U1, limited scope: approach C approved as the design basis for FU64-4B only, not as approval of FU64-4A as a whole or of the full ordering architecture, and not as implementation authorization (2026-12-03; sections 12 and 13); U11: W3 must select a reproducible set of links for the same committed state visible to each selection query, already-linked candidates continue to consume selection slots (option A), and the deterministic ordering expressions for all three selection queries are decided; a draft W3 specification incorporating these rules (`docs/F20_W3_Selection_Specification.md`) has been prepared and is pending review and approval (2026-12-03; sections 12 and 13); U7, direction only: replace the F19 `app.f19_*` trust mechanism through a separate F19 security fix before F20 W4/W6 integration (sections 12 and 13); U8, direction only: address F11's error-catching through a separate F11 fix preserving D340(2) (sections 12 and 13); U14, direction and scope only: address F4's error-catching through a separate F4 fix preserving D340(2), completed and verified before attachment operations become context entries, limited to protected context windows (option A; outside-context attachment operations are not in U14's scope) (2026-12-04; sections 3.6, 5.3, 12 and 13). U7, U8 and U14 do not authorize implementation. C7 (disposable verification environment) and the FU70 Option D disposable verification baseline are recorded in sections 12 and 13. 4D decisions B1 (scope, option ii), B2 (narrow D20 amendment adding `operation_id`), B6 (serialization version governance) and B9 (non-NULL `operation_id` for every newly protected event, fail closed) are recorded in sections 12 and 13 (2026-12-04); a 4D draft is in `docs/F20_4D_Serialization_Design.md`, pending review. These decisions do not authorize implementation. U3, chain activation: option (a), implemented through an inert deployment and one coordinated activation switch (owner, 2026-12-04; sections 6.1, 12 and 13), a design direction only. U21b, the total retry deadline, remains open.
**Scope:** FU64 stage 4A, deterministic event ordering, authorized by the project owner as a design-only task on 2026-12-03.
**Repository basis:** `origin/main` at `39df99b88aa858df5c3a658fbd86cdcca486887d`, read with `git show`. Requirements come from the reconciled `docs/F20_Audit_Event_Inventory.md` (cited as "inventory"), `docs/F20_Audit_Data_Classification.md` and `docs/F20_Documentation_Reconciliation_Proposal.md`.
**Companion stages:** 4B operation identity, 4C idempotency and retries, 4D hash compatibility (draft: `docs/F20_4D_Serialization_Design.md`, pending review). This document touches them only where ordering depends on them.

Labels used throughout:

| Label | Meaning |
|---|---|
| **[Approved]** | An approved decision (D-number), quoted or summarized from the inventory, section 8.1 |
| **[Observed]** | A fact read from source on `origin/main`. Not run. Where behaviour depends on PostgreSQL or platform runtime, it is also marked *runtime-unverified* |
| **[Proposed]** | A design choice made in this document. Not approved |
| **[Open]** | An unresolved question |
| **[Owner decision]** | A choice that needs project-owner or governance approval |

Abbreviations for source files on `origin/main`:

| Key | File |
|---|---|
| F5 | `supabase/migrations/20261015130000_f5_automated_data_logging.sql` |
| F6 | `supabase/migrations/20261015140000_f6_automated_record_linking.sql` |
| F13R | `supabase/migrations/20261115190000_f13_audit_event_recording.sql` |
| F19I | `supabase/migrations/20261119030549_f19_2_workflow_integrity.sql` |
| F19G | `supabase/migrations/20261119072711_f19_2_decision_status_guard.sql` |
| F1942 | `supabase/migrations/20261119130000_f19_5_4_2_event_provenance.sql` |
| F11 | `drizzle/migrations/0001_f11_requester_status_notifications.sql` |

## 1. Purpose and scope

This document designs how new protected `workflow_events` rows receive a deterministic position, so that the event sequence expresses the approved causal order of each logical operation.

In scope:

- per-chain sequence allocation and the minimal chain identity it needs;
- how the trusted writing mechanism allocates positions, and its transaction and lock rules;
- how trigger-generated W1 and W3 events are positioned relative to the W4 and W6 primary events;
- how ordering interacts with operation identity, retries, historical rows and serialization versions.

Out of scope (each stays open under its own follow-up): hashing and serialization layout (4D; FU8, FU38), idempotency records (4C; FU64), the full chain registry and successor transitions (FU62), event content and allowlists (FU69), W6's eligibility and pre-initialization entry point (FU60), and the W5 operation and attempt records (D329 to D340).

Preserved without exception: `workflow_events` stays the only general-purpose audit log (decisions 1 and 2); only trusted database functions and triggers create events (decision 5); users never create events; historical events are not rewritten (decision 4, D19, D305); ordinary request deletion is not assumed to be permitted (D1); amendments are supported before and after initialization (D286); no freezing of amount or funding source and no reject-and-resubmit process is assumed.

## 2. Relevant approved requirements

| Decision | Requirement relevant to ordering |
|---|---|
| **D4** | Per-request chains; no single global chain, to avoid serialization and deadlock risk |
| **D19** (amended by **D129**, clarified by **D150**) | Each request event chain has its own monotonically increasing sequence, restarting at 1 per chain; numbers are assigned while holding the parent `financial_requests` row lock; all six writers follow consistent locking; W2 must acquire the parent lock; `created_at` is a display timestamp, not the ordering mechanism |
| **D20**, **D129(2)** | The event hash covers the sequence number, `chain_id` and predecessor hash, and, under the narrow D20 amendment (B2, owner, 2026-12-04; D310(2)), `operation_id` |
| **D119(8)**, **D310** | New serialization versions apply only to new records; the first protected version should include `operation_id` |
| **D129(2)–(4)** | Every chain, including a request's first, has an immutable, globally unique `chain_id`; a registry records chains; each request has one active-chain routing reference on `financial_requests` |
| **D131(1)** | A request's first chain begins from the D27 request-specific baseline marker |
| **D132(3)–(7)** | Consecutive sequence numbers; missing or duplicate numbers are integrity incidents; one trusted writing mechanism for all six writers; lock the parent row, then resolve and recheck the active chain, then allocate, hash and insert in the same transaction; business change and event commit atomically; no later substitute events |
| **D146** | An authorized tombstone keeps its sequence position |
| **D150** | Chain transitions and writers take the same parent-row lock and recheck the active chain |
| **D157(4)** | Triggers support enforcement but are not an alternate route around the trusted operation path |
| **D184** | A protected business operation and its required event are one indivisible operation |
| **D257** | Several genuine status transitions of one operation keep their logical order through the chain sequence; no separate ordering mechanism |
| **D298** | Within one logical operation, the primary event precedes its consequential events, expressed by the sequence, not by timestamps or random IDs |
| **D299** | W4 order: approval event, then `status_changed` (only on a genuine change), then `routing_changed` (only on a meaningful change) |
| **D300** | W6 order: `request_amended`, then `request_updated` (if required), then `routing_changed`, then `record_linked`, then the single genuine `status_changed`; same-type events also in deterministic order (D300(6)) |
| **D286**, **D294**–**D297** | Amendments before and after initialization; an amended revision ends `submitted`; one genuine `status_changed` from `under_review`, none from `submitted`; no false initialization evidence |
| **D301**–**D306**, **D311** | Every new in-scope event has a trusted `operation_id` (dedicated UUID column); trigger events share it; historical NULLs stay unidentified and distinguishable from new omissions |
| **D307**, **D303(4)** | Trusted context comes from enforced database privileges and a trusted-operation boundary; `app.*` settings, headers and caller metadata are never trust carriers |
| **D308**, **D329** | One identity across a multi-transaction operation, held in protected state; W5 is one operation per request revision |
| **D312** | Synchronous W3 `record_linked` events share their causing operation's identity |
| **D313** | A recognized retry writes no duplicate events and reuses the original identity |
| **D339(9)** | L1: request row lock first, `w5_operations` row second; L2: `FOR UPDATE`, no shared-to-exclusive upgrade pattern; L5: W6 follows the compatible order |
| **D340(2)** | Context lifecycle: authenticate, lock (L1, L2), refuse an existing context, insert it, perform business writes while synchronous triggers consume it, delete exactly one row, then return; no error-trapping block between insertion and deletion may continue after an error; no deferred or commit-time consumer may depend on the context |
| **D340(3)** | Context table owner-only, all privileges revoked from API roles including `service_role`; a writer guard rejects UPDATE |
| **D340(4)** | W4 and W6 are context entries; W5 completion is a defensive entry |
| **D340(8)** | Platform behaviours (`xid8`, savepoints, nested triggers, PostgREST transactions, ownership) are verification prerequisites, not facts |

Follow-ups this design informs but does not close: **FU9** (per-writer integration and lock order), **FU62** (registry and identifiers), **FU64** (ordering, identity, idempotency), **FU60** (W6 and pre-initialization amendments), **FU70** (migration and tests).

**Reference note (FU60), corrected 2026-12-04.** FU60's full recorded scope in the inventory (section 8.2) begins with the structure of tampering-resolution, remediation and authorization evidence records, and also records W6 integration (D213), the amendment and pre-initialization questions (D282, D284 to D289, D292, D294 to D297, including the pre-initialization entry point) and relationship-change coverage, including link dismissal (D211). The FU60 citations in this document and in the inventory for those topics are therefore consistent with FU60's row. An earlier note recorded a reference mismatch; that finding rested on an incomplete reading of FU60's row and is withdrawn. FU60's definition and all D-text are unchanged.

## 3. Current architecture and observed behavior

### 3.1 Writers and triggers

**[Observed]** Triggers on `financial_requests`, `request_attachments` and `workflow_events` on `origin/main`:

| Table | Timing | Trigger (name order) | Source |
|---|---|---|---|
| `financial_requests` | BEFORE INSERT | `f19_assign_request_created_at`, `f22_normalize_financial_request`, `f4_enforce_request_metadata`, `f6_link_requester_profile`, `zz_f19_guard_request_created_at`, `zz_f19_guard_request_status` | F1941:105, 111; F22:54; F4:125; F6:64; F19G:527 |
| `financial_requests` | BEFORE UPDATE | `f19_guard_request_workflow_fields`, `f22_…`, `f4_…`, `update_financial_requests_updated_at`, `zz_f19_guard_request_created_at`, `zz_f19_guard_request_status` | F19I:265 and as above |
| `financial_requests` | AFTER INSERT OR UPDATE | `f11_notify_requester_status` (UPDATE OF `status`), `f5_log_financial_request` (W1), `f6_link_related_requests` (W3; UPDATE OF `grant_number`, `university_program`, `amount`, `department`, `funding_source`) | F11:43-45; F5:118-121; F6:249-252 |
| `request_attachments` | AFTER INSERT OR DELETE | `f4_sync_attachment_metadata`, `f5_log_request_attachment` (W2) | F4:165; F5:169-171 |
| `workflow_events` | BEFORE INSERT | `f19_guard_workflow_event_provenance` | F1942:145 |

(F22 is `20261015120000_f22_data_validation_gateways.sql`, F4 is `20261016120000_f4_automated_metadata_generation.sql`, F1941 is `20261119120100_f19_5_4_1_security_hardening.sql`.)

**[Observed, PostgreSQL semantics, runtime-unverified]**

- Triggers of the same timing and level fire in alphabetical order of their names. The AFTER row triggers on `financial_requests` therefore fire as `f11_notify_requester_status`, then `f5_log_financial_request` (W1), then `f6_link_related_requests` (W3).
- AFTER row triggers queued by a statement fire when that statement completes, before control returns to the calling PL/pgSQL function. Events written by W1 and W3 for an UPDATE inside W4 or W6 are therefore inserted before the function's next statement.
- `UPDATE OF col` triggers fire when the column appears in the `SET` list, whether or not its value changes.

### 3.2 W1 emission order

**[Observed]** `f5_log_financial_request` (F13R:27-166) writes, within one firing:

- on INSERT: `request_created` only (F13R:51-77);
- on UPDATE, in this fixed order: `status_changed` if `status` differs (F13R:79-95), `routing_changed` if `routed_to` differs (F13R:97-117), then `request_updated` if any tracked field differs (F13R:119-162).

### 3.3 W3 emission order

**[Observed]** `f6_link_related_requests` (F6:194-246) calls `f6_add_link` for up to 25 same-grant matches (`ORDER BY created_at DESC`, F6:205-208), up to 25 same-program matches (same order, F6:217-220), then up to 10 possible duplicates with **no `ORDER BY`** (F6:229-238). `f6_add_link` writes one `record_linked` event for the triggering request only when a link row is inserted (F6:176-190).

**[Observed]** Each `f6_add_link` call inserts two `request_links` rows (F6:176-178), and `request_links` has foreign keys to both requests (F6:124-125). Linking therefore also takes a `FOR KEY SHARE` lock on the *other* request's row (PostgreSQL semantics, runtime-unverified; section 7.4).

Two separate determinism questions follow, and this document treats them differently:

- **Order of the selected events (in scope for 4A).** Among the `record_linked` events one statement produces, the insertion order is not fully deterministic today. `created_at` ties have no tie-breaker, and the possible-duplicate loop has no defined order. Section 5.4 addresses this.
- **Selection of the related records (outside 4A).** Which requests get linked at all is also not fully deterministic. A `created_at` tie at the `LIMIT 25` boundary can select either row, and the possible-duplicate query returns an arbitrary 10 rows when more match. This is a question about W3's matching behaviour, not about ordering. It is recorded as a separate dependency (U11) and is not part of 4A.

**[Observed, disposable verification, 2026-12-03]** In a newly created disposable database (section 14.1), two concurrent W6 amendments on requests whose new grant numbers matched each other deadlocked, and PostgreSQL aborted one transaction with SQLSTATE `40P01`. One wait was the predicted row lock: the first transaction waited for the second's `FOR UPDATE` on its request. The other was a wait on the `request_links` unique index for the first transaction's uncommitted link rows (`while inserting index tuple … in relation "request_links"`), not the `FOR KEY SHARE` wait section 7.4 originally predicted. The interleaving was forced, so how often this happens naturally is unknown. Whether opposite-order link-pair inserts can deadlock on the unique index alone is unverified (section 14). Handling is decided by U15 (section 9).

### 3.4 W4 order today

**[Observed]** `f16_record_approval_decision` (F19I:1230-1560):

- locks the request row `FOR UPDATE` (F19I:1295-1299), then the stage row (F19I:1314-1319);
- completes the stage (F19I:1362-1372);
- on reject: updates `status` (F19I:1378-1380), then inserts `approval_rejected` (F19I:1389-1411);
- on final approval: updates `status` (F19I:1435-1437); on advancing approval: inserts the next stage, sets `app.f19_trusted_workflow_write` (F19I:1501), updates `status` and `routed_to` (F19I:1503-1507);
- then inserts `approval_approved` (F19I:1519-1545).

Resulting event order (runtime-unverified): W1 `status_changed`, W1 `routing_changed` (if any), then the approval event. This is inventory S39, contrary to D299. All of the approval event's content (message and metadata) is computed before the `financial_requests` UPDATE.

### 3.5 W6 order today

**[Observed]** `f19_amend_request_workflow` (F19G:49-365):

- locks the request row `FOR UPDATE` (F19G:85-89); refuses uninitialized requests (F19G:114-116, inventory S36);
- computes `changed_fields`, prior and new values (F19G:180-223) before any write;
- cancels active stages (F19G:228-233); sets both `app.f19_*` settings (F19G:235-236);
- first UPDATE: financial fields, `routed_to`, `metadata.routing`, `workflow_revision`, `status = 'submitted'`, `workflow_triggered_at = NULL` (F19G:238-250);
- inserts the amendment record (F19G:252-281), then `request_amended` (F19G:283-301);
- resets initialization state (F19G:303-340), restarts stage 1 (F19G:343);
- second UPDATE: `status = 'under_review'`, `workflow_triggered_at = now()` (F19G:345-349); marks initialization `completed` in `simulated` mode (F19G:351-356).

Resulting event order (runtime-unverified): from the first UPDATE, W1 `status_changed` (only if prior status was `under_review`), `routing_changed`, `request_updated`, then W3 `record_linked` (W3 fires on every amendment because four of its five trigger columns, `amount`, `funding_source`, `grant_number` and `university_program`, are in the `SET` list; the fifth, `department`, is not set by W6, and the `SET` list's `principal_investigator` is not a W3 trigger column); then `request_amended`; then from the second UPDATE, W1 `status_changed` (`submitted` to `under_review`). This is inventory S40 (also S28, S36, S37), contrary to D294 to D297 and D300.

### 3.6 Trust and side-effect mechanisms that ordering touches

- **F19 "S4"** **[Observed]**: `f19_guard_request_workflow_fields` allows protected-field and routing changes when `app.f19_trusted_workflow_write` or `app.f19_allow_amendment_write` is `on` (F19I:224-225). W4, W5 and W6 set them (F19I:627, 937-938, 1186, 1501; F19G:235-236). `docs/F19_Security_Hardening.md` §7 defers replacing this trust. D303(4) and D307(5) forbid `app.*` as a trust carrier for F20.
- **Provenance guard** **[Observed]**: non-owner inserts into `workflow_events` are trusted only when `current_user` equals the table owner (F1942:93-102). Ownership is runtime-unverified (inventory §2.4, §5.3).
- **F11** **[Observed]**: `f11_notify_requester_status` writes a notification on every status write and catches all errors in an `EXCEPTION WHEN OTHERS` block (F11:21-45). It fires before W1 by name order. Whether the drizzle migration set is applied to the same database as `supabase/migrations` is open (FU70). Because it fires on every status-changing UPDATE, it would run inside the D340 context window of W4 and W6. D340(2) does not permit an error-trapping block between context insertion and deletion that continues after an error. Compatibility must therefore be resolved before any implementation (U8). U8's decided direction is a separate F11 fix; that fix must be addressed and verified before the affected F20 implementation proceeds. This document does not change F11.
- **F4 attachment metadata** **[Observed]**: `f4_sync_attachment_metadata` fires on attachment INSERT and DELETE, before W2 by name order. It UPDATEs the parent request's `metadata` inside a block that catches `check_violation` and `raise_exception` (F4:131-167). That UPDATE locks the parent row and fires the `financial_requests` BEFORE and AFTER triggers; W1 records nothing, because `metadata` is not a tracked field. If attachment operations become context entries (D272, D307(4)), this block raises the same D340(2) question as F11 (U14). U14's decided direction is a separate F4 fix preserving D340(2); that fix must be completed and verified before attachment operations become context entries. U14 is limited to protected context windows (option A, owner, 2026-12-04): the F4 fix does not expand to attachment operations outside context windows under U14. Future F20 controls that execute on no-context `financial_requests` updates must be reviewed against F4's existing exception handler and must not silently rely on an error SQLSTATE that F4 traps; residual attachment paths outside context windows are handled as part of the relevant FU70 entry-point and residual-path work.
- **No sequence, chain or operation identity exists** (inventory G8, G9, S9). Events of one transaction share `created_at`, and `id` is random, so the current order of events is not recoverable from stored data.

## 4. Deterministic ordering requirements

Derived from section 2. Each item is a requirement the design must satisfy, not a new decision.

| # | Requirement | Source |
|---|---|---|
| R1 | Every new protected event has a `chain_id` and a sequence number unique and consecutive within that chain | D19, D129(3), D132(3) |
| R2 | Position is allocated under the parent `financial_requests` row lock, after rechecking the active chain, in the same transaction as the insert | D19, D132(5), D150 |
| R3 | Within one logical operation, the primary event has a lower position than every consequential event | D298 |
| R4 | W4 and W6 consequential events follow the D299 and D300 type orders; same-type events are in a deterministic order | D299, D300(6) |
| R5 | The order does not depend on timestamps, random IDs or trigger-name accidents | D298(3) |
| R6 | A rolled-back business operation leaves no event and no consumed position | D132(4), D132(6), D184 |
| R7 | A recognized retry writes no new events and consumes no positions | D313 |
| R8 | Trigger events receive the causing operation's identity through the trusted context, without `app.*` settings | D302, D307, D312 |
| R9 | The design works within D340(2): no deferred or commit-time consumer, no error-trapping block that continues after an error between context insertion and deletion | D340(2) |
| R10 | Historical rows keep NULL chain, sequence and operation identity and stay distinguishable from newly missing values | D305, D306(6), D311 |
| R11 | Lock order is compatible with D339 L1, L2 and L5 and with chain transitions | D150, D339(9) |
| R12 | Pre-initialization and post-initialization amendments obey the same ordering rule | D286(6), D300(7) |

## 5. Proposed sequence-allocation design

### 5.1 Position allocation

**[Proposed]** Positions come from a transactional per-chain counter, not from a PostgreSQL `SEQUENCE` object.

- PostgreSQL sequences are non-transactional. A rolled-back transaction leaves a gap, and D132(3)–(4) treat a gap as an integrity incident. A transactional counter that rolls back with the transaction satisfies R6.
- The counter lives on the chain's registry row as a head: the last allocated sequence number, and (from 4D onward) the last event hash. Allocation increments it under the locks in section 7. A unique constraint on (`chain_id`, sequence) is a backstop that turns any logic error into a rejected transaction rather than a duplicate position.
- Reading `MAX(sequence)` instead of keeping a head is a possible alternative. It needs an index scan per event and gives no stored predecessor hash for 4D, so the head-row form is preferred.

*Cross-reference (owner decision, 2026-12-05):* The head-row proposal above was later approved as part of RG-1 to RG-7 (FU62 chain registry, recorded in `docs/F20_4D_Serialization_Design.md`, section 1). Under those decisions:

- The registry table is `request_event_chains`.
- The head is stored on the registry row as `head_sequence` and `head_hash`.
- `head_hash` is the value the next event must carry as its `previous_hash` (the D27 marker hash while `head_sequence` is 0).
- The head is observed stored state, not a checkpoint.

Uniqueness of (`chain_id`, `chain_sequence`) is approved separately under PE-1 to PE-5 (FU13). The proposal text above is kept unchanged as the original proposal. This note records the later approval and does not reword it.

### 5.2 The trusted writing mechanism

**[Proposed]** One internal, owner-only append function is the only code that inserts protected events (D132(5)). Given a request, event content, actor, provenance and operation identity, it:

1. takes or confirms the parent `financial_requests` row lock (`FOR UPDATE`);
2. resolves the active chain and rechecks it (D150), creating the request's first chain if none exists (section 6.1);
3. locks the chain head row and increments its counter;
4. (4D, later) computes the hash over the D119 serialization including `chain_id`, sequence and `operation_id` (D20, D129(2), D310);
5. inserts the event and updates the head, in the same transaction.

Names, signatures and the exact privilege model are not decided here. The function is not executable by `PUBLIC`, `anon`, `authenticated` or `service_role`, consistent with D340(3). Business entry functions and consumer triggers call it with owner privileges.

### 5.3 Ordering within an operation: staged consequences

This is the core of the design. The analysis that leads to it is in section 8, and the alternatives are in section 11.

**[Proposed]** For every context-entry operation (D340(4)):

1. The entry function takes its locks and creates the D340 context.
2. It writes its **primary event first**, through the append function, before any business write. This gives the primary event the operation's first position (R3).
3. It performs its business writes. When W1 or W3 fire and find a valid context for the current transaction and request, they **stage** each consequential event instead of inserting it. A staged event carries its content, the context reference and an ordering key (section 5.4).
4. Before deleting the context, the entry function **flushes** the staged events in ordering-key order through the append function, so they receive consecutive positions after the primary event. It then confirms that nothing is left staged for this context, and deletes the context (D340(2)(f)).

**[Proposed]** Staged events are held in a private, transaction-scoped staging table, separate from the context table:

- The D340(3) writer guard rejects UPDATE on the context table, so staged events cannot accumulate on the context row. A separate insert-only staging table avoids that.
- It follows the D340(3) privilege model: one owner, all privileges revoked from API roles including `service_role`, RLS enabled without policies.
- Staged rows exist only between context insertion and deletion. The entry function deletes them as it flushes, and a rollback removes them with everything else. They are never committed, so they are transient operational state like the context row itself, not audit records. `workflow_events` remains the only audit log (decisions 1 and 2).

**Staging isolation requirements [Proposed].** Each staged event must belong to exactly one request, one transaction, one context and one operation. These are the guarantees 4A needs. How they are implemented is listed separately below.

| # | Requirement | How it is met |
|---|---|---|
| S-1 | One context per transaction | D340(2)(c): the entry function refuses an existing context. The context's transaction key is unique (the constraint itself is 4B work) |
| S-2 | A trigger finds the active context only through the approved transaction-identity mechanism | D340(1) approves an `xid8` transaction identity: `pg_current_xact_id()` in entry functions and `pg_current_xact_id_if_assigned()` in consumer triggers. This is an approved design choice but is **unverified** (D340(8)). 4A depends on it and defines no other mechanism. If verification fails, 4A's staging needs whatever replacement 4B adopts. No session setting, header or caller value may substitute (D307(5)) |
| S-3 | Request binding | A trigger stages an event only when the row that fired it is the context's request (the inserted or updated row for W1; the triggering request `_a` for W3). Otherwise it raises (D340(6), (7)). The flush rechecks every staged row's request against the context |
| S-4 | Operation binding | A staged row carries no operation identity of its own. The flush writes the context's `operation_id` (section 6.2) |
| S-5 | No orphaned staged rows | Each staged row references its context row, without cascading deletion. Deleting a context that still has staged rows then fails, which makes an unflushed event a hard error by construction |
| S-6 | No duplicate staging | The same consequence may not be staged twice for one context, while legitimately repeated events stay representable. Properties and per-type rules are set out below ("S-6 in detail") |
| S-7 | Staging order is recorded | A staging ordinal, scoped to one context, records the order in which events were staged. It is not the audit-chain sequence. See "S-7 in detail" below |

**Fail-closed outcomes [Proposed].** Each of these raises an error and rolls back the whole transaction. No partial flush can survive.

| Condition | Outcome |
|---|---|
| More than one context found for the transaction | raise |
| Staged event's request differs from the context's request | raise |
| Duplicate staged event (S-6) | raise through the uniqueness constraint |
| Append fails during flush (lock, chain recheck, constraint, provenance guard) | raise |
| Staged rows remain when the context is deleted, including rows staged after the flush | context deletion fails (S-5) and raises |
| A trigger fires on a context-requiring path but no context exists | raise once protected behaviour is activated (U2, decided: option (ii); section 8.6) |
| An error is trapped and execution continues between context insertion and deletion | not permitted by D340(2). The F11 remediation direction is decided under U8, but the separate F11 fix remains to be completed; the F4 remediation direction is decided under U14, but the separate F4 fix remains to be completed |

**Scope split between 4A and 4B.**

| FU64-4A (this document) | FU64-4B (operation identity design) |
|---|---|
| The S-1 to S-7 guarantees as requirements | The context and staging table schemas, names and constraints |
| Ordering keys and flush semantics | The transaction-identification implementation and its verification (D340(1), (8)) |
| The fail-closed outcomes above | `operation_id` generation and how consumer triggers read the context |
| Which operations stage and which events are primary | Ownership, privileges and the writer guard (D340(3)) |

**S-6 in detail: duplicate prevention [Proposed].**

The two cases the rule must tell apart:

- A **duplicate** is the same consequence of the same business write staged more than once. Examples are a trigger firing twice for one row change, or two triggers covering the same change.
- A **legitimate repeated event** is a separate, genuine consequence that happens to have the same type. Examples are several `record_linked` events for different requests, or two genuine status transitions in one operation (D257).

The rule must reject the first and keep the second. A per-event-type duplicate rule must:

1. be scoped to one context, so that staged events of different contexts never collide;
2. be derived only from trusted, deterministic content of the staged event (its type and identifying attributes), never from timestamps, random values or the staging ordinal. An ordinal is different for every row, so a key containing it would never detect anything;
3. never give two genuine, distinct consequences the same key (no false rejection);
4. always give two stagings of the same consequence the same key, or fail an equivalent check (no missed duplicate);
5. raise and roll back when violated (fail closed, as in the table above).

Event types fall into kinds that need different rules:

| Kind | Event types | Proposed rule | Reason |
|---|---|---|---|
| Set-like | `record_linked` | Uniqueness on (context, `record_linked`, link type, linked request) | **[Observed]** W3 writes a link event only when its `(request, linked request, link type)` row is new (`request_links_unique`, F6:130; F6:176-181). A genuine operation therefore cannot produce the same link event twice |
| Transition-like | `status_changed`, `routing_changed` | Continuity instead of a content key. Within one context, the first staged transition's `from` must equal the value the request had when the context was created, and each later transition's `from` must equal the previous one's `to`. This is checked at staging and again at flush. How the starting value is captured is 4B work | A content key such as (from, to) would wrongly reject a legitimate repeat of the same pair (for example A→B, B→A, A→B), which D257 requires to keep. Continuity keeps every genuine transition and still rejects a duplicate: a second copy of A→B directly after A→B breaks the chain, because its `from` (A) differs from the previous `to` (B) |
| Not yet specified | `request_updated`, and any type added later | **[Open]** Whether one operation may produce more than one `request_updated` (for example from two UPDATE statements), and therefore what its key is, depends on the event specifications (D300(3): "if separately required"; FU69). No key is proposed until then (U18) | — |
| Primary events | `approval_approved`, `approval_rejected`, `request_amended`, `workflow_initialized`, `workflow_failed` | Not staged; written once by the entry function (steps 2 and 4 above) | — |

**D257 representability.** Transition-like types are checked for continuity, not uniqueness. Any number of genuine transitions of the same type in one operation can therefore be staged, and S-7 keeps them in their actual order. Under D294–D296 a corrected W6 produces at most one status transition, so the general case matters for future operations more than for W6.

**S-7 in detail: the staging ordinal [Proposed].**

- **Scope.** One context. Ordinals are compared only among the staged rows of the same context; rows of different contexts are never ordered against each other.
- **Not the audit sequence.** The ordinal is never written to `workflow_events`, never hashed and never committed. The audit position is assigned only at flush, by the chain head counter (section 5.1).
- **Gaps are harmless.** D132(3)–(4) require consecutive numbers in the committed chain sequence. The ordinal is not part of any chain, so gaps in it (for example from a shared sequence object) cannot violate D132. The only property that matters is that ordinals strictly increase in staging order within the context.
- **Same-type order.** Each UPDATE statement's AFTER triggers fire when that statement completes (section 3.1), and the entry function runs its statements in a fixed order. Two genuine transitions of the same type are therefore staged in the order they happened and receive increasing ordinals. The flush sorts by type rank, then ordinal, and so writes them in that order (D257). For `record_linked` the flush uses the section 5.4 tie-break instead, because W3's loop order carries no meaning.
- **Source.** Any mechanism that strictly increases within one transaction qualifies, for example an identity column or a count of rows already staged for the context. The choice is 4B work; the property must be verified (section 14).

### 5.4 Ordering keys

**[Proposed]** Each staged event has an ordering key made of:

1. an **operation-specific type rank** taken from the approved order for that operation (table below);
2. a **deterministic tie-break** within the same type, independent of trigger loop order.

| Operation | Primary event (written first) | Consequential type ranks | Source |
|---|---|---|---|
| W4 approval decision | `approval_approved` or `approval_rejected` | 1 `status_changed`, 2 `routing_changed` | D299 |
| W6 amendment (before or after initialization) | `request_amended` | 1 `request_updated`, 2 `routing_changed`, 3 `record_linked`, 4 `status_changed` | D300 |
| Request creation (D271) | `request_created` | 1 `record_linked` | D298, D290, D312; **Decided** (U5 part A, owner, 2026-12-03) |
| Ordinary edit (D280–D285) | `request_updated` (exactly one per successful edit, D285) | 1 `record_linked` (zero or more, only when `department` actually changes and W3 produces new link events; ordered by U4); no `status_changed`, no `routing_changed`, no other consequence types | D285, D298, D312; **Decided** (U5 part B, owner, 2026-12-03; completed 2026-12-04). A future consequence type must receive an approved rank before it is included |
| W5 completion (defensive entry) | `workflow_initialized` or `workflow_failed` | none expected (D340(13)) | D340(4) |

**[Owner decision U4, 2026-12-03]** Deterministic ordering of several staged `record_linked` events in one context (D300(6)):

1. *Link-type rank:* `same_grant` = 1, `same_program` = 2, `possible_duplicate` = 3.
2. *Within each link type:* linked request ID ascending, using PostgreSQL's native `uuid` ordering. UUIDs are not converted to text or any other representation.
3. *No ordinal fallback:* the staging ordinal (S-7) is not used as a fallback key. The order is independent of W3's matching-loop order (section 3.3) and of the physical `request_links` insertion order (U23).
4. *Duplicates:* identical (`link_type`, `linked_request_id`) values within one context are a duplicate. The duplicate is rejected and the transaction fails under the S-6 fail-closed rule (section 5.3).
5. *Unranked link types:* a link type without an approved rank fails closed. Introducing another link type requires updating this rule.
6. *Staged fields:* `link_type` and `linked_request_id` are kept as separate fields on the private staging row, independently of the final event content defined by FU26.

Scope: U4 governs staged `record_linked` events on trusted-context paths. On no-context paths, W1 and W3 fail closed once protected behaviour is activated (U2, decided: option (ii); section 8.6). U4 controls audit-event order, not physical link-row insertion order, which U23 governs (section 9). FU26, FU53 and FU65 remain open.

The tie-break orders whatever set of `record_linked` events W3 actually staged. It does **not** make W3's selection deterministic: which related requests are linked under `LIMIT` (section 3.3) can still vary. That is a separate dependency (U11), outside 4A.

Several `status_changed` events in one operation keep their actual transition order (D257). Under D294–D296 a corrected W6 produces at most one. The intra-type key for status events is therefore the staging ordinal (S-7). That order is deterministic because the entry function's statements run in a fixed order.

### 5.5 Request creation and the primary-first rule for INSERT

For request creation the primary event (`request_created`) is produced by W1 on the INSERT itself, so it cannot be written before the business write. Under staging, W1 stages it with rank 0, and W3 stages `record_linked` with rank 1. The flush preserves R3. This applies only once request creation becomes a context entry (D271, D340(12)), which is open.

**How creation differs from W4 and W6.**

| Aspect | W4 and W6 | Request creation |
|---|---|---|
| Parent row before the operation | Exists and is committed | Does not exist |
| Lock before the first business write | `FOR UPDATE` on the existing row (F19I:1295-1299; F19G:85-89) | Not possible: there is nothing to lock. Not needed for the new row either: until commit, it is invisible to other transactions (PostgreSQL MVCC; runtime-unverified) |
| Primary event | Written by the entry function before business writes | Staged by W1 during the INSERT, then flushed first (rank 0) |
| First chain | Usually exists, or is created lazily at the operation's first event | Always created in the creating transaction |

**[Proposed] Creation sequence** (once a D271 entry point exists):

1. authenticate, then run the request-creation idempotency check (4C; D317–D320);
2. establish the context. The context is bound to a request (D340(6)), but the request row does not exist yet. The request ID therefore has to be known before the INSERT. The binding requirements are below ("Binding a context to a request that does not exist yet");
3. INSERT the request row. W1 stages `request_created`, and W3 stages any `record_linked` events. W3's foreign-key locks fall on *other* requests (section 7.4);
4. flush. The append function takes `FOR UPDATE` on the new row. That is permitted within the creating transaction, because the row is visible to its own transaction (runtime-unverified, section 14). It creates the first chain and gives `request_created` sequence 1;
5. delete the context; commit.

**Binding a context to a request that does not exist yet [Proposed requirements; implementation is 4B].**

Generating the request ID before the INSERT gives the context something to name, but on its own it binds nothing. The ID could collide with an existing request; the INSERT could fail or use a different ID; a staged event could be attributed to a row this operation did not create. Two properties have to be kept apart:

- **Identity binding.** The context states which request this operation is creating, and every staged event must belong to exactly that request (S-3).
- **Referential integrity.** Every committed event refers to a request row that exists. **[Observed]** The existing foreign key `workflow_events.request_id REFERENCES financial_requests(id)` (base migration `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:61`; inventory §2.2) already enforces this when the flush inserts the events, which happens after the row exists. It does not need to be enforced on the context row. A foreign key from the context to `financial_requests` could not be satisfied before the INSERT in any case.

Guarantees 4B must provide, on which 4A depends:

| # | Guarantee |
|---|---|
| B-1 | The request ID is generated by the trusted entry function and is never accepted from the caller (consistent with D303(3)) |
| B-2 | The context records the request ID and marks itself as a *creation* context. When the context is created, no request with that ID exists |
| B-3 | W1 stages `request_created` only for a creation context, and only when the inserted row's ID equals the context's ID. Any other INSERT into `financial_requests` inside the context raises (S-3) |
| B-4 | Before the flush, trusted code confirms that the row exists, is visible to this transaction and was inserted by this operation, not merely that some row with that ID exists. The mechanism is **[Open]** and must be verified (section 14; U20) |
| B-5 | If the INSERT fails for any reason, including a primary-key collision, the whole transaction rolls back and takes the context and any staged rows with it. Nothing is left dangling |
| B-6 | The committed request-creation idempotency record (D315, D317–D320) is keyed by the caller-held key, not by the generated request ID. A rolled-back attempt leaves no record, so its generated ID is discarded and a retry generates a new one. Only the ID of a committed creation is ever recovered (D320). This is consistent with U19 (section 6.2): the operation ID generated in a rolled-back attempt does not survive either |

Whether this takes the form of a non-referencing request column on the context, a separate creation-context form, or another structure is 4B work (U16).

**Relationship to the D27 baseline marker [Approved, D27, D131(1)].** A request's first chain begins from a deterministic, request-specific baseline marker that incorporates the request ID and a fixed version identifier; it is not a hash of historical events. **[Proposed]** The marker is not a `workflow_events` row and occupies no sequence position. The first protected event has sequence 1. Under 4D, its predecessor hash will be the SHA-256 of the serialized marker (D119(6)). This holds both for a newly created request, whose first protected event is `request_created`, and for an existing request with only historical events, whose first protected event is whatever its next protected operation writes. **[Open]** Whether the marker is stored as a separate record with its own ID (FU38), and when it is materialized relative to lazy chain creation (U6).

## 6. Chain identity and operation identity

### 6.1 Minimal chain identity

**[Approved]** D129(2)–(4) require a `chain_id` per chain, a registry and an active-chain routing reference on `financial_requests`.

**[Proposed]** Ordering needs only this subset of the registry: `chain_id`, `request_id`, predecessor chain (NULL for a first chain), chain state, and the head (last sequence; last hash from 4D). The rest of FU62 (marker IDs, timestamps, protection of registry facts under D152) stays open.

**[Proposed]** A request's first chain is created **lazily** by the append function, under the parent lock, when the first newly protected event for that request is written. This matches D40 and D41: a request without newly protected events stays `pending initial verification`, and nothing exists to anchor until then. Eager creation for every existing request at deployment is the alternative. It would create registry rows for requests that may never receive a protected event, but it would simplify the routing reference.

**[Open]** Whether the active-chain routing reference on `financial_requests` (D129(4)) is set when the first chain is created. Setting it is an UPDATE of `financial_requests`, which fires the BEFORE guards and the AFTER triggers (W1 sees no tracked change; W3 does not fire, because the column is not in its `UPDATE OF` list). Its interaction with the F19 field guard and with D152 (the routing pointer is never trusted by itself) needs design under FU62.

*Cross-reference (owner decision, 2026-12-05):* The minimal registry subset proposed above was later approved as RG-1 to RG-7 (FU62 chain registry, recorded in `docs/F20_4D_Serialization_Design.md`, section 1). Under those decisions:

- The table is `request_event_chains`.
- The head is stored on the registry row (`head_sequence`, `head_hash`). `head_hash` is the next event's `previous_hash`.
- The initial chain states are `active` and `frozen` only.

FU38 qualification: a first chain's `baseline_marker_id` is NULL, because the D27 marker is recomputed from `request_id` rather than stored. If FU38 later establishes a stored D27 marker ID, RG-1 and R6 need a separate owner decision.

These remain **[Open]** and are not decided by RG-1 to RG-7:

- U6: lazy or eager first-chain creation, and when the active-chain routing reference is set.
- U13: names, signatures and privileges.

The **[Proposed]** and **[Open]** paragraphs above are kept unchanged as the original proposal. This note does not reword them.

**[Decided (owner, 2026-12-04): U3, option (a), direction only]** When a chain starts relative to hashing (4D). If sequenced events were written before the first protected serialization version exists, they would have positions but no hashes. Two options:

- (a) activate chains, positions and hashes together in production, so the first chain's first event is also the first hashed event;
- (b) allow an unhashed sequenced period and treat it as part of the historical baseline.

Option (a) was recommended, with the decision held until the 4D design existed. **Decided (owner, 2026-12-04, U3):** option (a), implemented through an inert deployment and one coordinated production activation switch (section 12). It keeps "newly protected event" meaning one thing (D20, D40), and it matches D310's preference that `operation_id` is in the first protected version. The recommendation separates two activities:

- **Development and testing.** The counter, append function, staging and flush could be built and exercised in newly created disposable environments before 4D exists, once implementation and verification are separately authorized (C7). Events written there are test data, not protected events.
- **Production activation.** Under option (a), production activation of sequence allocation and production activation of the first protected hash version must be coordinated as one rollout step, so that no production event receives a position without a hash. Under option (b), they could be activated separately, with the unhashed period documented as part of the baseline.

For the first chain's starting point (the D27 marker), see section 5.5.

### 6.2 Operation identity on ordered events

**[Approved]** D306: a dedicated `operation_id` UUID column. D307 and D340: trigger events receive it through the trusted context. D312: synchronous W3 events share the cause's identity.

**[Proposed]**

- The entry function generates `operation_id` server-side (D303) and records it on the context row.
- The primary event is written with it directly.
- W1 and W3 find the context through the D340(1) mechanism (S-2, section 5.3), which is approved but unverified. The staged row stores the context reference, and the flush writes each event with the context's `operation_id`, not with any value supplied by the trigger (S-4).
- A context and request mismatch fails closed (D340(6), (7); S-3).
- How `operation_id` is generated and how triggers read the context are 4B work (section 5.3, scope split).
- **Retries [Owner decision U19, 2026-12-03].** A definitively rolled-back attempt may receive a new `operation_id` on its next attempt; an `operation_id` generated inside a rolled-back transaction does not survive the rollback. If an operation committed, or its outcome is uncertain, a recognized retry recovers the original committed `operation_id` through the idempotency mechanism (D313(5), D315; 4C). `operation_id` and the idempotency key remain distinct (D270(6), D304). The owner approved this as the interpretation of D270(3) under which D303, D304, D270(3), D270(6) and D311 are preserved. It is recorded as a note in inventory section 8.4; D270's wording is unchanged. For identities already committed in protected multi-transaction state, see section 6.3.

W3's events therefore share the identity of the operation whose UPDATE fired W3 (D312). Ordering never groups events by request or actor (D302(3)). Grouping is only by context.

### 6.3 Multi-transaction operations

**[Approved]** D308 and D329: one identity across transactions, held in protected state. W5 is one operation per request revision.

**[Proposed]** Each transaction of a multi-transaction operation allocates positions only for its own events, in its own transaction, under the parent lock. The operation identity comes from the protected operation state (for W5 the per-revision operation record, D331 and D339(8)), not from the transaction ID (D308(3)). The chain sequence reflects the real serialization order of those transactions. Events of other operations on the same request may fall between them, which is correct: D298 orders events *within* one operation, and every W5 completion writes a single event. **[Open]** Whether any future multi-transaction operation needs a primary-before-consequence rule across its transactions. None is identified on `main` today.

**[Owner decision U19, W5 boundary, 2026-12-03]** If an operation identity has already been committed in protected multi-transaction state, such as the W5 per-revision operation state, later transactions of the same logical operation preserve and reuse that identity, including after one of those later transactions rolls back. The U19 new-identity rule (section 6.2) applies only when the earlier attempt's identity was never committed. D308, D329 and D331 are unchanged.

## 7. Locking, transactions and concurrency

### 7.1 Lock order

**[Proposed]** One global order for every transaction that writes protected events:

1. the parent `financial_requests` row, `FOR UPDATE` (D19, D132(5), D339 L1);
2. for revision-sensitive W5 work, the `w5_operations` row, `FOR UPDATE` (D339 L1, L2);
3. other business rows of the same request (for example `approval_stage_tracking`, which W4 already locks second: F19I:1314-1319);
4. the chain registry head row, `FOR UPDATE`, taken inside the append function.

Chain transitions (D129(9), D150) take the same parent lock first, so a writer and a transition cannot interleave. Because every protected writer holds the parent lock from entry until commit, a flush always sees the same active chain that the primary event used. The D150 recheck inside the append function remains as a defensive check.

Taking the parent lock first also serializes every other protected path on the same request behind it. The order of secondary locks on that request's other rows (stage rows, initialization state, chain head) therefore cannot cause a deadlock between two protected paths on the same request. Two sources of deadlock remain, and section 7.4 traces both path by path:

- paths that touch the parent with a weaker lock before a stronger one (lock strengthening);
- locks on *other* requests' rows, taken by W3's link inserts.

### 7.2 Transaction boundaries

**[Proposed]** For one context-entry operation, everything happens in one transaction: lock, context insert, primary event, business writes, staging, flush, context and staging cleanup. This satisfies D132(6), D184 and D340(2). Nothing is deferred to commit time.

### 7.3 Lock-upgrade hazards to resolve

**[Observed, PostgreSQL semantics, runtime-unverified]**

- A foreign-key check takes a `FOR KEY SHARE` lock on the referenced row. Inserting a `request_attachments` row therefore takes `FOR KEY SHARE` on the parent request before W2 runs. If W2 then takes the parent lock `FOR UPDATE` (D19 requires the parent lock), each transaction upgrades from a shared to an exclusive lock. Two concurrent attachment inserts for the same request can deadlock. This is the pattern D339 L2 rules out for revision-sensitive work.
- An `UPDATE` of `financial_requests` takes `FOR NO KEY UPDATE` on the row. A trigger that then requests `FOR UPDATE` on the same row strengthens the lock, which can wait on, or deadlock with, other transactions that hold `FOR KEY SHARE` through child inserts.

- The F4 attachment trigger UPDATEs the parent (F4:148-154), which takes `FOR NO KEY UPDATE` on the parent after the attachment insert has already taken `FOR KEY SHARE`. That is a second strengthening step on the same path, before W2 runs.
- Linking takes `FOR KEY SHARE` on the other request's row (section 3.3). `FOR UPDATE` conflicts with `FOR KEY SHARE`, while `FOR NO KEY UPDATE` does not.

**[Proposed]** Every protected operation takes the parent row `FOR UPDATE` **before** its first business write: W4 and W6 already do (F19I:1295-1299; F19G:85-89). The attachment operation (D272) needs an entry point that does the same. The append function's own `FOR UPDATE` is then a re-lock the transaction already holds. Request creation cannot lock first (section 5.5), but its new row is invisible to other transactions until commit. **[Open]** Paths that are not yet entry points (browser inserts, direct client updates, owner SQL) cannot be made safe this way until D271, D278 and D309 replace them. See section 7.4 and section 12.

### 7.4 Path-by-path lock order

Lock modes follow PostgreSQL row-locking semantics. Every row below is **[Observed]** from source for the "today" column and is runtime-unverified. The "proposed" column is **[Proposed]**.

| Path | Today: locks in order of acquisition | Parent `FOR UPDATE` before first business write? | Proposed order | Status |
|---|---|---|---|---|
| **W2 attachment insert** (browser, `src/lib/requests/browser-submission.ts:32-34`) | insert attachment row; foreign key takes `FOR KEY SHARE` on parent; F4 UPDATEs parent (`FOR NO KEY UPDATE`; F4:148-154); W1 fires, writes nothing; W2 inserts event (F5:146-159) | No | D272 entry: parent `FOR UPDATE`; (context, if attachments become entries); insert; F4 update and W2 append reuse the held lock | **Unsafe until** a D272 entry point replaces the direct insert |
| **W2 attachment delete** (direct API, uploader only, `20261202120000_f20_attachment_authorization.sql`:101-112) | delete attachment row (no parent lock from the foreign key); F4 UPDATEs parent (`FOR NO KEY UPDATE`); W2 checks the parent exists (F5:138-144) and inserts event | No | as above | **Unsafe until** a trusted delete entry point exists (D272); whether such a path is in scope is open (inventory §3.10) |
| **W2 during request deletion** | W2 writes nothing (F5:138-144) | n/a | n/a | Request deletion is not permitted (D1; FU1). Out of scope |
| **W1 request creation** (browser insert, `browser-submission.ts:12-16`) | insert new row (invisible until commit); foreign keys lock referenced rows such as the requester's profile; W1 writes `request_created`; W3 inserts links, taking `FOR KEY SHARE` on *other* requests | Not possible; not needed for the new row | section 5.5 sequence | **Unsafe for staging and identity until** a D271 entry point exists. W3's locks on other requests can wait, but cannot form a cycle through the uncommitted new row |
| **W1 ordinary updates** (direct client UPDATE under the RLS policy, S34; routing write `src/lib/workflow/initialize-workflow.ts:151-163`) | UPDATE takes `FOR NO KEY UPDATE`; BEFORE guards; W1 writes events; W3 fires if financial columns are in the `SET` list | No | D280–D285 edit entry point; routing written by the trusted path (D329(4)); parent `FOR UPDATE` first | **Unsafe until** replaced (D278, D309) |
| **W1 owner SQL** | as above | No | governance, not design | Outside trusted paths; FU50, FU70 |
| **W3 linking** (inside whichever operation fires it; F6:194-246) | per link: `FOR KEY SHARE` on the triggering and the other request (foreign keys, F6:124-125); reads other requests without locks | n/a (runs inside its caller) | unchanged locks; events staged (section 5.3) | **Cross-request deadlock (U15):** reproduced in disposable verification (section 3.3) with one row-lock wait and one `request_links` unique-index wait. Handled by bounded caller-level retry (U15, section 9); D339 unchanged |
| **W4 approval** (F19I:1230-1560) | request `FOR UPDATE` (1295-1299); stage `FOR UPDATE` (1314-1319); stage UPDATE; next-stage INSERT (foreign key on the already-locked parent); request UPDATE (W1; W3 does not fire because `status` and `routed_to` are not in its column list); event | Yes | request `FOR UPDATE`; context; primary append (chain head lock); stage rows; business writes; staging; flush (chain head held); delete context | Same-request order safe |
| **W6 amendment** (F19G:49-365) | request `FOR UPDATE` (85-89); active stages UPDATE (228-233); request UPDATE (W1 and W3); amendment INSERT; event; initialization-state upsert (303-340); stage INSERT (343); request UPDATE; initialization-state UPDATE | Yes | request `FOR UPDATE`; when old W5 operations are read, their rows second (D339 L1, L5); context; primary append; stage and initialization rows; business writes; flush; delete context | Same-request order safe. W3 cross-request hazard applies (U15). Structure correction under FU60 |
| **W5 claim** (F19I:394-520) | request `FOR UPDATE` (415-417); initialization state `FOR UPDATE` (443-445, 462-464); no event | Yes | request, then the per-revision operation row (D339 L1, L2) | Compatible. Legacy RPC retirement under D339(7) |
| **W5 completion** (F19I:529-684) | request `FOR UPDATE` (560-562); initialization state `FOR UPDATE` (570-572); stage INSERT (629); request UPDATE of `workflow_triggered_at` (635; W1 writes nothing, W3 does not fire); initialization-state UPDATE; event (654) | Yes | request; operation row (L1); context (defensive entry, D340(4)); its single event through the append function | Compatible |
| **Chain transition** (D129(9), D150; not implemented) | none today | Yes (D150) | parent `FOR UPDATE`; registry rows (predecessor, successor, head); marker; routing-reference UPDATE on `financial_requests` (fires guards and W1; no tracked change) | Design only (FU62) |

**D339 compatibility.** Every protected path takes the request row first (L1). Revision-sensitive W5 work takes its operation row second (L1). Entry paths take `FOR UPDATE` before any weaker lock on the parent, so they never strengthen a lock (L2). W6 reads old operations in the request-then-operation order (L5). The chain head is always last. The remaining tension is the W3 cross-request case: `FOR NO KEY UPDATE` on the parent would not conflict with `FOR KEY SHARE`, but D339 L2 requires `FOR UPDATE` for revision-sensitive transactions, and a weaker lock could still leave a cycle on the `request_links` unique index (unverified; section 3.3). U15 resolves the case by bounded caller-level retry (section 9). This document does not change D339.

## 8. W1/W3/W4/W6 event-ordering analysis

### 8.1 The conflict

Under current semantics (section 3), consequential events are inserted at the end of each UPDATE statement, before the entry function writes its primary event. Two separate problems follow:

1. **Primary-after-consequence (W4 and W6).** The primary event is written after the W1 and W3 events it causes. This contradicts D298, D299 and D300 (S39, S40).
2. **Wrong order among consequences (W6).** Even if the primary event is moved first, W1 emits `status_changed`, then `routing_changed`, then `request_updated` (section 3.2), and W3 fires after W1 in the same statement. D300 requires `request_updated`, `routing_changed`, `record_linked`, `status_changed`. W1's fixed internal order matches D299 for W4 (status before routing) but contradicts D300 for W6.

Problem 2 means that no fixed trigger emission order can satisfy both D299 and D300, because the two decisions order `status_changed` and `routing_changed` differently relative to the other types. The order of consequences must depend on the operation.

### 8.2 Approach A: insert the primary event before the business UPDATE

The entry function writes its primary event first; triggers keep inserting directly.

- **Feasibility [Observed]:** W4 computes its whole event before its UPDATE (section 3.4); W6 computes `changed_fields` and revisions before its first UPDATE (F19G:180-226). Moving the insert earlier is mechanically possible for both.
- **W4:** satisfies D299 as long as W1 keeps its internal order. The approval event comes first, then W1 `status_changed`, then `routing_changed`.
- **W6:** fixes problem 1 only. Problem 2 remains. Splitting W6's UPDATE into several statements cannot fix it either. `record_linked` is caused by the financial-field write, which is also the write that causes `request_updated`, while D300 places `routing_changed` between them. Either `routing_changed` comes before `request_updated`, or `record_linked` comes before `routing_changed`.
- **Robustness:** the result depends on trigger names and W1's internal branch order, which D298(3) is meant to rule out.
- **D340(2):** compatible. Nothing is deferred.
- **Verdict:** necessary but not sufficient. It is part of the proposed design (step 2 of section 5.3).

### 8.3 Approach B: reserve sequence positions before the business UPDATE

The entry function reserves a block of positions per expected consequence type; triggers fill them.

- Consequences are conditional and variable in number: `status_changed` only on a genuine change, `routing_changed` only on a meaningful change, and up to 60 `record_linked` events. Unused reservations would be gaps, which D132(3)–(4) treat as integrity incidents. Filling them with placeholders would invent events, which D300(5) forbids.
- Making gaps disappear requires renumbering after the fact. That amounts to holding the events back and numbering them at the end, which is approach C with extra steps.
- **D340(2):** compatible only if renumbering happens before context deletion.
- **Verdict:** not viable as stated.

### 8.4 Approach C: stage consequences, flush in specification order (proposed)

Described in section 5.3.

- **D298–D300:** satisfied by construction. The primary event is written first, and consequences are numbered by an operation-specific rank plus a deterministic tie-break. Trigger names and W1's internal branch order stop affecting the stored order. This determinism covers the *order* of the events actually staged. It does not cover W3's *selection* of which requests to link (section 3.3; U11).
- **Isolation:** the S-1 to S-7 guarantees and the fail-closed outcomes in section 5.3 tie every staged event to one request, transaction, context and operation.
- **D132:** allocation, (future) hashing and insertion happen in the same transaction under the parent lock. Nothing is a later substitute (D132(7)), because staged events are written before the same transaction commits.
- **D157(4):** triggers do not create an alternate route; with a context they only stage, and the entry function writes.
- **D340(2):** staging is synchronous consumption during step (e). The flush happens in the entry function before step (f). No deferred or commit-time consumer exists. Rollback removes the context, the staged rows and any written events together.
- **Costs:** a second private table; changes to the W1 and W3 trigger functions (they must detect a context and stage); one more code path to test. A write that fires W1 or W3 inside a context but is not flushed must fail closed. The entry function checks that nothing remains staged before deleting the context.
- **Behaviour without a context:** discussed in section 8.6.
- **Verdict:** proposed. It is the only approach examined that satisfies R3 to R5 and R9 together.

### 8.5 Other approaches examined

- **D. Deferred constraint triggers that reorder at commit.** Contradicts D340(2): no deferred or commit-time consumer may depend on the context, and the deferred backstop is not adopted. Rejected.
- **E. Store a priority column and sort on read.** The sequence would no longer express causal order, contrary to D298(3) and D257(3). Rejected.
- **F. Generate consequences explicitly in entry functions and suppress W1/W3 under context.** Each entry function would compute `status_changed`, `routing_changed`, `request_updated` and `record_linked` itself. This duplicates W1 and W3 logic in every entry function, so the two can drift, and it weakens D194 detection of operations completed without their events. It also does not remove the need for W1 and W3 on non-context paths. Not preferred. It would become attractive only if W1 and W3 were retired entirely, which no decision proposes.
- **G. Coalesce intermediate status writes during flush.** W6 currently writes `submitted` and then `under_review` (S28). Staging could drop the intermediate event, but that makes the audit trail depend on post-hoc filtering. D296(4) already says intermediate writes are not genuine, so the better fix is for the corrected W6 to make only the genuine status write (D295). **[Proposed]** No coalescing; the flush writes every staged event. W6's correction belongs to FU60 and FU70.

### 8.6 Behaviour when no trusted context exists

Paths on `main` that fire W1 or W3 without any entry function: the browser request insert (`src/lib/requests/browser-submission.ts:9-19`), the `initializeWorkflow` routing write (`src/lib/workflow/initialize-workflow.ts:151-163`), other direct client updates under the RLS UPDATE policy (S34), and owner SQL.

| Option | Effect | Conflicts |
|---|---|---|
| (i) Write immediately, in trigger order, without operation identity | Keeps today's paths working | New in-scope events would omit `operation_id`, contrary to D311(3) and D309(4) |
| (ii) Fail closed | No unidentified or misordered events | Breaks request creation, the routing write and direct edits until D271, D278 and D309 replacements exist |
| (iii) Transitional: (i) until replacements land, then (ii) | Allows staged migration | Needs an explicit, time-bounded exception to D311(3) and a marker distinguishing these rows |

**Background (question put to the owner as U2; now decided below).** The question was which option applies, and when. Option (ii) is the end state required by D309. The decision is tied to the migration order in FU70: the replacements for direct writes must land before, or together with, chain activation.

**[Owner decision U2, 2026-12-03]: option (ii), fail closed.** W1 and W3 fail closed when a path requiring a trusted transaction context has no valid context. They do not write new audit events without an `operation_id`. Rollout requirements:

1. Replacement trusted entry points for request creation, routing and ordinary edits are delivered and verified before protected behaviour is activated.
2. Once protected behaviour is activated, W1 and W3 refuse to write when the required trusted context is absent.
3. No temporary exception to D311(3) is approved. Option (iii) is not authorized.
4. This decision does not authorize implementation or premature disruption of existing functionality.

### 8.7 Pre-initialization and post-initialization amendments

**[Approved]** D286 and D297: one amendment process for both conditions; before initialization the request stays `submitted` and no initialization evidence is written.

**[Proposed]** The ordering rule does not depend on initialization state. A pre-initialization amendment writes `request_amended` first, then the staged `request_updated`, `routing_changed` and `record_linked` events in D300 order, and no `status_changed` (D295(3), D296(3)). Whether it uses a revised W6 or a separate entry point, whether it writes `request_amended` at all, and how it handles revision and initialization state stay open under FU60. Nothing here freezes `amount` or `funding_source` or assumes reject-and-resubmit.

## 9. Retry and idempotency considerations

- **Rollback (R6).** The head counter, staged rows and events roll back together, so a failed attempt consumes no positions. This is why a PostgreSQL `SEQUENCE` is not used (section 5.1).
- **Recognized retry (R7, D313).** When the 4C idempotency check recognizes a retry, it returns the original result before any business write and before the primary event is written. The order in the entry function must therefore be: authenticate, lock, idempotency check, context and primary event, business writes, flush. Under D328(5) for W4, the idempotency check comes before the mutable stage checks. The exact placement relative to authorization (D209) is 4C work.
- **Uncertain outcomes (D133(5), D190).** Not re-executed until reconciled, so no positions are consumed.
- **Concurrency.** Two concurrent attempts on the same request serialize on the parent lock. The second sees the first's committed idempotency record (4C) or a changed business state, and writes nothing if it is a recognized retry.
- **Operation identity on retry (D270(3)).** A recognized retry writes no events, so the original events keep their original `operation_id` and positions.

**Deadlock victims (U15) [Analysis; the owner's decision follows as "U15 decision" below].**

When PostgreSQL detects a deadlock, it aborts one transaction with an error (SQLSTATE `40P01`) and lets the other continue (PostgreSQL semantics; runtime-unverified for this schema, section 14). Under this design that is safe for integrity:

- **The outcome is definite, not uncertain.** The victim's transaction rolls back in full: business writes, context, staged rows, any events already appended, the chain head increment and any idempotency record written in that transaction. This is the D133(5) case "the original transaction rolled back and no committed idempotency record exists", for which a safe retry is permitted. It only becomes the uncertain case if the caller never receives the error (for example after a lost connection). D133(5) and D190 already cover that case through reconciliation against the committed idempotency record.
- **It is not an integrity incident.** D132(4) and D127 treat gaps, duplicates and broken links in a *committed* chain as incidents. A deadlock victim commits nothing and leaves no gap, because the head counter rolls back with it (section 5.1). It is an expected operational failure, to be reported and, where the operation allows, retried. How often it happens is operational monitoring evidence for the trusted writing processes (D195), not integrity evidence.
- **The retry cannot happen inside the database transaction.** An aborted transaction cannot continue. Catching the error inside the entry function would be an error-trapping block between context insertion and deletion, which D340(2) does not permit. Any retry is a new transaction, started by the caller (the server function) and presenting the same idempotency key.

What must hold across such a retry:

| Item | Requirement |
|---|---|
| Idempotency key | The caller presents the same key (D314). The victim committed no idempotency record, so the retry is a fresh attempt of the same logical operation, not a recognized retry (D313 applies only once an attempt has committed) |
| Business state | The victim's changes were rolled back, so the retry starts from the current committed state and re-runs every authorization and business check. It may now fail for a genuine business reason, for example because another reviewer decided W4's stage in the meantime (D328(6)). That is a business conflict, not a retry failure |
| Event positions | The victim consumed none. The retry receives whatever positions are next when it runs. Positions are never reserved across attempts |
| Operation identity | No event or idempotency record of the victim survives, so no committed evidence refers to the victim's `operation_id`. **[Owner decision U19, 2026-12-03]** The next attempt may receive a new `operation_id`; the victim's identity does not survive the rollback. A committed operation ends up with exactly one identity, which a recognized retry recovers through the idempotency mechanism (sections 6.2 and 6.3) |

**U15 decision [Owner decision, 2026-12-03]: bounded caller-level retry.**

- **Scope.** Every operation that produces W3 events:
  - W6 amendments;
  - pre-initialization amendments, when they write W3 financial columns;
  - request creation;
  - ordinary edits, when they write a W3-triggering column.

  W4, W5, the `initializeWorkflow` routing write, the F4 and F6 metadata and profile updates, W2 and chain transitions do not write W3's columns (section 7.4). Request creation is in scope, but its retry cannot be implemented until its trusted server-side entry point exists (D271). Existing direct browser paths cannot receive caller-level retry, because no trusted server-side caller sits between them and the database. They must be retired in accordance with D278 and D309. They have not been removed: the browser request insert is still in source (`src/lib/requests/browser-submission.ts:12-16`), and direct client updates of W3 columns remain possible under the RLS UPDATE policy (S34).
- **Where.** In the trusted server-side caller, outside the database transaction. Every attempt uses a new transaction. No retry logic runs inside the database. D339 and D340(2) are preserved.
- **What is retried.** Only SQLSTATE `40P01`, with at most three attempts in total (the initial attempt and two retries) and jittered delays as decided in U21a (below). Being a W3-producing operation places an operation within U15's design scope; it does not by itself cause a retry. A retry happens only when the trusted server-side caller receives SQLSTATE `40P01`, and W3 membership does not authorize an automatic retry for any other error.
- **Retry delays (U21a, decided by the owner, 2026-12-03).** The first retry delay `d1` is uniformly random between 200 and 300 ms. The second retry delay `d2` is uniformly random between 750 and 1,250 ms. Both delays occur between attempts, in the trusted server-side caller, outside any database transaction. U21a changes nothing else in this decision: at most three attempts, retry only on SQLSTATE `40P01`.
- **Total retry deadline (U21b, open and deferred).** No numeric total deadline is selected. The decision is deferred until hosted runtime limits, database timeout settings and actual timing evidence are available (section 14, question 28). Principle preserved: a deadline gate may prevent another retry from starting, but it must not abort an in-flight RPC.
- **What is not retried automatically.** Validation, authentication, authorization, timeout and uncertain transport errors. Uncertain outcomes are reconciled through the idempotency mechanism (D133(5), D190; 4C) and are never blindly retried.
- **Operational correlation ID.** One correlation ID associates all attempts of the same caller operation. It is for operational diagnostics and monitoring only, is distinct from `operation_id` and from the idempotency key, is never written to `workflow_events` and is never treated as an audit identity.
- **Monitoring.** Deadlock frequency, retry attempts, exhausted retries and patterns are observed using the correlation ID (D195). Numerical thresholds are intentionally deferred until operational evidence exists after implementation.
- **Exhausted retries.** Only after all three attempts have definitively failed with deadlock rollbacks, the user sees exactly: "Your changes couldn't be saved because of a temporary system conflict. No changes were saved. Please try again." The message is never used for uncertain outcomes (D276).
- **U22 — Decided (owner, 2026-12-03).** Ordinary edits write `department` only when its value actually changes, and omit it from the update when it is unchanged, so that an unchanged department does not cause a W3-triggering write. A changed department remains subject to the existing W3 audit-event rules and U15 retry rules.
- **U23 — Decided (owner, 2026-12-03).** W3 link-pair inserts use a canonical, deterministic ordering. Competing transactions must use the same ordering when inserting link pairs, so that they do not acquire conflicting resources in inconsistent orders. This is a supplementary deadlock mitigation targeting the `request_links` unique-index wait identified in section 3.3. It reduces deadlock risk but does not guarantee that deadlocks are eliminated. U23 is independent of U15: the bounded retry and recovery strategy above remains in place regardless of U23.

  **Exact canonical ordering rule (owner, 2026-12-03):**

  1. *Within each link pair:* given request IDs A and B, the directional row from the lower ID to the higher ID is inserted first, followed by the row from the higher ID to the lower ID.
  2. *Across pairs:* pairs are sorted by their normalized tuple (`lower_request_id`, `higher_request_id`) in ascending order.
  3. *Collection before insertion:* the complete set of link pairs selected by the existing matching logic is collected first, then sorted canonically, and only then are both directional rows of each pair inserted in canonical order.
  4. *Separate from audit-event order:* link-row insertion order does not determine audit-event order. The order of staged `record_linked` events is governed separately by the section 5.4 tie-break (U4, decided).
  5. *No change to link selection:* matching criteria, limits and which links are selected are unchanged (U11 unchanged). The rule governs insertion order only.
  6. *ID comparison (clarification, owner, 2026-12-03):* request IDs are compared using PostgreSQL's native `uuid` ordering, ascending. "Lower" and "higher" in items 1 and 2 mean smaller and larger under that ordering: within each pair, the direction from the smaller UUID to the larger UUID is inserted first, followed by the reverse direction, and pairs are sorted lexicographically by (`lower_request_id`, `higher_request_id`) using native PostgreSQL `uuid` comparison. UUIDs are not converted to text or any other representation for comparison.
  7. *Tie-break for identical normalized pairs (owner, 2026-12-03):* when several selected link pairs have the same normalized request UUID tuple but different link types, they are ordered by the approved U4 link-type rank ascending (`same_grant` = 1, `same_program` = 2, `possible_duplicate` = 3; section 5.4). The complete physical insertion order is therefore: (a) collect the complete selected set and sort it before inserting any rows; (b) sort by (`lower_request_id`, `higher_request_id`) ascending, using native PostgreSQL `uuid` comparison; (c) where normalized pairs are identical, sort by link-type rank ascending; (d) for each pair, insert the smaller-UUID-to-larger-UUID direction first, followed by the reverse direction. Reusing the U4 ranks here does not link the two rules: physical `request_links` insertion order never determines audit-event order, which U4 alone governs. If a selected link has a link type without an approved U4 rank, insertion ordering fails closed; the operation must not proceed with an implicit or fallback rank.
- **Still open.** U21b, the total retry deadline, is needed to finalize the retry timing; U21a, the jitter ranges, is decided. The verification in sections 13 and 14 also remains open. D339 is unchanged.

## 10. Historical-record compatibility

**[Approved]** Historical events stay unchanged, unidentified and an unverified baseline (decision 4, D4, D19, D27, D305, D311). The first chain begins from the D27 marker (D131(1)).

**[Proposed]**

- New columns (`chain_id`, sequence, `operation_id`) are nullable for historical rows and are never backfilled.
- New rows must have all three. A candidate enforcement mechanism is a `CHECK` constraint added with `NOT VALID`: PostgreSQL enforces such a constraint for new and updated rows without validating existing rows. That matches D306(6) and D311(5) without a separate historical-status column (D311(6)). The repository already uses `NOT VALID` for the actor foreign key (inventory §2.2). Because append-only enforcement (F20.1.2) forbids updating historical rows, the constraint is never applied to them. This is a candidate, not a decision. It must be verified, and it interacts with exceptional trusted administrative paths (D311(9)).
- The constraint can only be added in the same rollout step that switches every writer to the append function. Otherwise existing writers would start failing. See section 13.
- Historical rows keep their current order. Their relative order cannot be reconstructed (`created_at` ties, random `id`), and nothing in this design attempts it (D305(4)).
- Tombstones (D146) keep their positions, so erasure does not create gaps.

### 10.1 Serialization-version compatibility

No protected serialization version exists yet (D310(4)). The ordering fields this design introduces, `chain_id` (D129(2)), sequence (D20) and `operation_id` (D310), are exactly those the first version must cover. 4D therefore needs no ordering-specific version change, provided the first version is defined after this design is settled. Integer encoding of the sequence follows D119(4). Later versions apply only to later records, and earlier records keep their versions (D119(8)).

## 11. Alternatives considered and tradeoffs

| Topic | Proposed | Alternatives | Main reason |
|---|---|---|---|
| Position source | Transactional head counter on the chain row | PostgreSQL `SEQUENCE`; `MAX(sequence)+1` | Gaps on rollback (D132(4)); no stored head for 4D |
| Intra-operation order | Primary first, then staged consequences flushed by rank | A alone; B reservation; D deferred reordering; E sort on read; F explicit generation | Only C satisfies D299 and D300 together within D340(2) (section 8) |
| Staging store | Private insert-only staging table | Context-row column; temporary table; in-memory | The D340(3) guard rejects UPDATE on the context row; temporary tables depend on session behaviour that pooling makes unreliable (to be verified under D340(8)) |
| `record_linked` tie-break (U4, decided) | Link-type rank, then linked request ID by native `uuid` ordering; no ordinal fallback | W3 loop order; `created_at` | Loop order has no tie-breaker (section 3.3). Orders the selected set only; W3's selection is U11 |
| First chain creation | Lazy, at the first protected event | Eager for every request at deployment | Matches D40 and D41; no rows for requests that never get protected events |
| Chain activation | Together with the first hashed version | Unhashed sequenced period | Keeps "newly protected" unambiguous; D310 preference |
| Intermediate status writes | Not written (fix W6 under FU60) | Coalesce during flush | Avoids post-hoc filtering of audit evidence |
| Deadlock handling (U15, decided) | Bounded caller-level retry of `40P01`, a new transaction per attempt (section 9) | Weaker parent lock mode; retry inside the database; canonical ordering of W3 link-pair inserts | A weaker lock conflicts with D339 L2; in-database retry conflicts with D340(2); canonical ordering is adopted separately as a supplementary mitigation (U23, decided), not as a replacement for retry |

## 12. Unresolved decisions and dependencies

| # | Question | Depends on | Type |
|---|---|---|---|
| U1 | Approve approach C (staged consequences with primary-first) as the ordering architecture. **Decided, limited scope (owner, 2026-12-03):** approach C is approved as the design basis for FU64-4B only: the primary event is written first, trigger-generated consequences are staged privately and then flushed in the deterministic approved order through one append mechanism in the same transaction; private staging is not a second committed audit log (sections 5.3 and 8.4). This is a design-direction decision. It is not approval of FU64-4A as a whole or of the full ordering architecture, and it does not authorize implementation | this document | **Decided** (limited scope) |
| U2 | Behaviour of W1 and W3 without a trusted context: option (i), (ii) or (iii) of section 8.6, and its time bound. **Decided (owner, 2026-12-03): option (ii).** W1 and W3 fail closed on a context-requiring path without a valid context and write no new audit event without an `operation_id`. Replacement trusted entry points for request creation, routing and ordinary edits are delivered and verified before protected behaviour is activated; after activation W1 and W3 refuse to write without the required context. No temporary exception to D311(3); option (iii) not authorized. Does not authorize implementation or premature disruption of existing functionality (section 8.6) | D271, D278, D309, FU70 | **Decided** |
| U3 | Activate chains and positions in production only together with the first hashed version (section 6.1, option (a)); disposable-environment development and testing are separate. Its gate, owner review of the 4D request-event version 1 and D27 marker sections (P3, `docs/F20_4D_Serialization_Design.md`), was met on 2026-12-04. **Decided (owner, 2026-12-04): option (a), implemented through option C:** activate chain IDs, sequence positions, previous hashes and event hashes together; no newly protected production event may receive a sequence position without its event hash, and no interval of sequenced-but-unhashed protected events is permitted; chain structures and append functions may be deployed beforehand in an inert state; protected-chain behaviour is enabled through one coordinated production activation switch, with external checkpointing (B8) and all other required activation prerequisites ready. This is a design direction only: no chain, sequence, hash, append function, checkpoint infrastructure or activation mechanism is implemented, and nothing is authorized for implementation. U6 and FU38 (D27 marker materialization and storage) and FU70 (activation planning and prerequisite sequencing) remain open, and whether or when existing requests receive their first chain is not decided beyond what is already approved | 4D, D310, B8, FU70 | **Decided** (direction only) |
| U4 | The `record_linked` tie-break key (section 5.4). **Decided (owner, 2026-12-03):** link-type rank (`same_grant` = 1, `same_program` = 2, `possible_duplicate` = 3), then linked request ID ascending by native PostgreSQL `uuid` ordering; no staging-ordinal fallback, independent of W3 loop order and `request_links` insertion order; identical (`link_type`, `linked_request_id`) in one context is a duplicate and fails closed under S-6; an unranked link type fails closed; `link_type` and `linked_request_id` kept as separate staging-row fields independent of FU26 content. Governs staged events on trusted-context paths; no-context paths fail closed once protected behaviour is activated (U2, decided: option (ii)) | D300(6) | **Decided** |
| U5 | Consequence ranks for request creation and ordinary edits. **Part A, request creation: Decided (owner, 2026-12-03):** `request_created` is the primary event and `record_linked` follows as its consequence, following D298 and D290. **Part B, ordinary edits: Decided (owner, 2026-12-03; completed 2026-12-04):** exactly one `request_updated` per successful ordinary edit (D285) is the primary event; zero or more `record_linked` events may follow, only when `department` actually changes and W3 produces new link events, ordered by the approved U4 rule (`same_grant`, `same_program`, `possible_duplicate`, then linked request ID ascending by native PostgreSQL `uuid` ordering). No `status_changed`, no `routing_changed` and no other consequence types are part of the approved ordinary-edit event set. A future ordinary-edit consequence event type must receive an owner-approved event rank before it is included. The behaviour for an unexpectedly encountered unranked consequence event type is not decided. U4 governs audit-event order only; physical link-row insertion order remains under U23. FU69 is a downstream dependency for `record_linked` event content and metadata privacy only, not for this ordering (section 5.4) | D271, D280–D285, D298 | Part A **Decided**; part B **Decided** |
| U6 | Lazy vs eager first-chain creation, and when the active-chain reference is set | FU62, D152 | **[Open]** |
| U7 | Replacement of F19 S4 (`app.*` trust) for W4 and W6: within this work or as a prior F19 fix. The proposed context could serve the field guard, but that is not designed here. **Decided direction (owner):** replace the F19 `app.f19_*` trust mechanism through a separate F19 security fix, with its own design and review, before F20 W4/W6 integration. This is a design direction only; it does not authorize implementation of the F19 fix or of F20 work | D303(4), D307(5), `docs/F19_Security_Hardening.md` §7 | **Decided** (direction only) |
| U8 | F11's error-trapping trigger runs between context insertion and deletion for every status write in W4 and W6. D340(2) does not permit error-trapping blocks there that continue after an error. Its only trapped error is its own notification insert, but the rule as written covers it. **Must be resolved before implementation.** Possible directions, none chosen here: (a) an owner clarification, recorded separately and not as an edit to D340, that D340(2) does not cover a block whose trapped errors are confined to its own non-audit side effect; (b) a separately authorized F11 change so that it does not trap errors inside a context window, which would change F11's documented behaviour of keeping the request when a notification fails; (c) another restructuring the owner authorizes. This document does not change F11. **Decided direction (owner):** address the F11 error-catching issue through a separate F11 fix, preserving D340(2); errors must not be swallowed during the protected context window. This is a design direction only; it does not authorize implementation of the F11 fix or of F20 work | D340(2), D340(8), FU70 | **Decided** (direction only) |
| U9 | W6 correction: a single genuine status write (D295), no initialization evidence before initialization (D297), and the pre-initialization entry point | FU60, FU70 | **[Open]** |
| U10 | Entry points for attachments (D272) and request creation (D271) that lock the parent first or, for creation, follow section 5.5 (section 7.4) | D271, D272, FU70 | **[Open]** |
| U11 | Determinism of W3's *selection* under `LIMIT` (which links are created). The section 5.4 tie-break orders the selected set only and does not solve this. A separate dependency, outside 4A; it must be addressed in W3's specification if reproducible linking is required. **Decided at principle level (owner, 2026-12-03):** W3 must select a reproducible set of links when evaluated against the same committed database state. This does not require the selection to stay identical across different database states or over time. The existing matching criteria, filters and selection limits are preserved initially and are not changed by this decision (`same_grant` up to 25, `same_program` up to 25, `possible_duplicate` up to 10; section 3.3). The principle decision itself did not prescribe tie-breakers or SQL ordering expressions; these are decided separately below. **Already-linked candidates, decided (owner, 2026-12-03): option A.** Already-linked candidates continue to consume W3 selection slots; no exclusion check against `request_links` is added before the selection limits are applied. The existing limit semantics are preserved (`same_grant` up to 25 matching candidates, `same_program` up to 25, `possible_duplicate` up to 10). Every candidate the query selects is still passed to `f6_add_link`, and existing rows are handled by the existing `ON CONFLICT DO NOTHING` behaviour. This preserves current selection behaviour and changes no matching criteria, filters or numeric limits; it does not settle deterministic selection ordering, and it leaves the existing D211 context for dismissed links unchanged. **Deterministic selection ordering, decided (owner, 2026-12-03):** `same_grant`: `created_at DESC, id ASC`; `same_program`: `created_at DESC, id ASC`; `possible_duplicate`: `ABS(EXTRACT(EPOCH FROM (created_at - NEW.created_at))) ASC, created_at DESC, id ASC`. For all three queries, `id` is compared using PostgreSQL's native `uuid` ordering, never text conversion; the ordering establishes a total order before the existing selection limit is applied; and the unique, non-null request ID resolves any remaining ties. **Snapshot consistency, decided (owner, 2026-12-03):** reproducibility is evaluated against the committed statement snapshot visible to each individual selection query. The three W3 queries need not share one common snapshot; a concurrent commit between separate queries may be visible to a later query, which is permitted and does not violate the per-query reproducibility requirement. This is not a guarantee of identical results across different database states or over time. **Outstanding:** a draft W3 specification incorporating these approved rules has been prepared (`docs/F20_W3_Selection_Specification.md`) and is pending review and approval; it is not yet approved. U11 governs which links are selected before U4 (event order) and U23 (insertion order) apply. Does not authorize implementation | W3 specification; FU69 (downstream only: `record_linked` event content and metadata allowlist under D211(6) and D211(8); does not affect candidate selection, ordering or limits) | **Decided** (principle, option A, ordering expressions, per-query snapshot); W3 specification draft prepared (`docs/F20_W3_Selection_Specification.md`), pending review and approval **[Open]**; outside 4A |
| U12 | Enforcement mechanism for D311 (the `NOT VALID` candidate) and exceptional administrative paths | D311(9) | **[Open]** |
| U13 | Final names, signatures and privileges of the append function, context, staging and registry objects | D340(11), FU62 | **[Open]** |
| U14 | F4's attachment-metadata trigger traps `check_violation` and `raise_exception` while updating the parent (F4:147-158). If attachment operations become context entries, this raises the same D340(2) question as U8. **Decided direction (owner, 2026-12-04):** address F4's error-catching behaviour through a separate F4 fix, preserving D340(2); errors raised during the protected context window must not be swallowed; the separate F4 fix must be completed and verified before attachment operations become context entries. No implementation mechanics are selected. This is a design direction only; it does not authorize implementation of the F4 fix or of F20 work, and the fix must still be designed, reviewed, separately authorized, implemented and verified. **Scope decided (owner, 2026-12-04): option A.** U14 remains limited to protected context windows; the F4 fix does not expand to attachment operations outside context windows under U14. Future F20 controls that execute on no-context `financial_requests` updates must be reviewed against F4's existing exception handler and must not silently rely on an error SQLSTATE that F4 traps; residual attachment paths outside context windows are handled as part of the relevant FU70 entry-point and residual-path work. This does not select implementation mechanics or authorize implementation | D340(2), D272, D307(4) | **Decided** (direction and scope only) |
| U15 | Cross-request deadlocks from W3, reproduced in disposable verification (section 3.3). **Decided (owner, 2026-12-03):** bounded caller-level retry, as recorded in section 9 ("U15 decision"). Finalizing the retry timing depends on U21b (U21a is decided) and on the verification in sections 13 and 14. U22 is decided and applies when ordinary edits are implemented. U23 is decided as an independent, supplementary mitigation and does not replace or change the retry strategy | D339(9), D133(5), D190, D195, D276, D340(2), sections 7.4 and 9 | **Decided** |
| U16 | For request creation, the structure that binds a context to a request that does not yet exist. Guarantees B-1 to B-6 (section 5.5) state what it must achieve; generating the ID alone is not sufficient | D271, D340(6), 4B | **[Open]** |
| U17 | If D340(8) verification shows the `xid8` transaction identity does not behave as D340(1) assumes inside triggers, subtransactions or PostgREST transactions, staging isolation (S-2) needs the replacement 4B adopts | D340(1), D340(8), 4B | **[Open]** |
| U18 | S-6 for types not yet specified: whether one operation may produce more than one `request_updated`, its duplicate key, and how the continuity starting values for transition-like types are captured at context creation | D300(3), FU69, 4B | **[Open]** |
| U19 | Operation identity across retries. **Decided (owner, 2026-12-03):** a definitively rolled-back attempt may receive a new `operation_id`; a committed or uncertain outcome recovers the original committed identity through the idempotency mechanism; identities already committed in protected multi-transaction state (W5) are preserved and reused. Recorded in sections 6.2 and 6.3 and as a note in inventory section 8.4 | D270(3), D270(6), D303, D304, D308, D311, D313(5), D315, D329, D331 | **Decided** |
| U20 | Mechanism for B-4: confirming before the flush that the request row was inserted by this operation, not merely that a row with that ID exists | D271, 4B, D340(8) | **[Open]** |
| U21 | Retry timing for U15, within the production server runtime limits. **U21a, decided (owner, 2026-12-03):** `d1` uniformly random between 200 and 300 ms, `d2` uniformly random between 750 and 1,250 ms, between attempts and outside the database transaction (section 9). **U21b, open and deferred:** the numeric total retry deadline, pending hosted runtime limits, database timeout settings and timing evidence; a deadline gate may prevent a further retry but must not abort an in-flight RPC | U15, section 14 | U21a **Decided**; U21b **[Open]** |
| U22 | Whether the ordinary edit operation writes `department` only when it changes. This decides whether every ordinary edit fires W3 and so falls under U15 retry. **Decided (owner, 2026-12-03):** ordinary edits write `department` only when its value actually changes; when it is unchanged, the field is omitted from the update rather than written, avoiding an unnecessary W3-triggering update. When it changes, the update remains subject to the existing W3 audit-event rules and U15 retry rules (section 9) | D280, U15, FU70 | **Decided** |
| U23 | Whether to adopt canonical ordering of W3 link-pair inserts as a separate mitigation for the `request_links` unique-index wait. **Decided (owner, 2026-12-03):** adopt canonical, deterministic ordering of W3 link-pair inserts, used identically by competing transactions. A supplementary mitigation: it reduces but does not eliminate deadlock risk. Independent of U15, whose bounded retry strategy remains in place (section 9). **Exact rule (owner, 2026-12-03):** within a pair, the lower-ID-to-higher-ID row first, then the reverse row; pairs sorted ascending by (`lower_request_id`, `higher_request_id`), with identical normalized pairs ordered by the U4 link-type rank ascending; the complete selected set is collected and sorted before any insertion; IDs are compared using native PostgreSQL `uuid` ordering, never a text or other representation. Insertion order does not determine audit-event order (governed by U4, decided) and does not change link selection (U11 unchanged); recorded in section 9 | W3 specification, section 3.3 | **Decided** |
| C7 | Disposable verification environment. **Approved (owner):** a newly created disposable environment is authorized only for the approved observational checks (section 14.1). Not authorization to use an existing F14 stack or to perform unrelated implementation work | D145(6), D340(8) | **Approved** (limited scope) |
| FU70 baseline | Migration baseline for disposable verification. **Approved (owner): option D:** apply all 20 `supabase/migrations` first, then Drizzle `0001` and `0002`; Drizzle `0000` is not applied (section 14.1). A disposable verification baseline only, not a permanent migration policy | FU70 | **Approved** (disposable verification only) |
| B1 (4D scope) | **Decided (owner, 2026-12-04): option ii.** 4D covers request-event serialization, the D27 first-chain marker and the common primitive encoding shared by every structure governed by D119. The common primitive encoding must be reusable by request events, investigation records, both marker types, checkpoint manifests and other D119 structures. 4D does not need to complete the full layouts of investigation records, checkpoint manifests or fingerprints; those remain within their follow-ups (FU42, FU55, FU56, FU64). This decision does not authorize implementation. | D119, D137, FU8, FU38 | **Decided** |
| B2 (D20 amendment) | **Decided (owner, 2026-12-04):** narrow documentation amendment adding `operation_id` to D20's integrity field list, consistent with D310(2) and D310(4); all other D20 requirements are preserved (inventory section 8.1, D20). This decision does not authorize implementation. | D20, D310 | **Decided** |
| B6 (version governance) | **Decided (owner, 2026-12-04):** every new serialization version requires explicit project-owner approval; each approved version has a permanently retained specification and corresponding test vectors; existing approved versions are never silently modified; historical records remain verifiable using the version originally assigned to them; an approved but unsupported version follows D119(9) (`verification incomplete`); an unapproved version is an integrity incident. The publication location and registry mechanism are not approved. This decision does not authorize implementation. | D119(3), D119(8), D119(9), D137(5) | **Decided** |
| B9 (operation identity) | **Decided (owner, 2026-12-04):** every newly protected event must have a valid, non-NULL `operation_id`, including events generated through trusted administrative paths; there is no exception for trusted administrative paths. If a newly protected event cannot obtain its required operation identity, the operation fails closed. Historical events remain unchanged and retain their existing NULL `operation_id` values; no backfilling or inference is permitted. This decision does not authorize implementation. | D301, D305, D306, D310, D311 | **Decided** |

## 13. Proposed implementation prerequisites

None of these is authorized. They are what a future implementation authorization would need first.

1. Owner decisions: U3 is decided as a direction only (option (a), through an inert deployment and one coordinated activation switch; owner, 2026-12-04; section 12). Other decisions (U2 and U4 are decided; U7 and U8 are decided as directions only, through separate F19 and F11 fixes that are not authorized by this document; U1 is decided only in limited scope, as the FU64-4B design basis, and does not approve FU64-4A as a whole or the full ordering architecture, or authorize implementation). U5 is decided: part A, request creation, and part B, ordinary edits (`request_updated`, then any `record_linked` events ordered by U4; owner, 2026-12-04).
2. **Resolution of D340(2) compatibility for F11 (U8)** before any context-entry implementation, and for F4 (U14) before attachment operations become context entries. For U8 the owner has decided the direction (a separate F11 fix preserving D340(2)); that fix must still be designed, reviewed and separately authorized. For U14 the owner has decided the direction (a separate F4 fix preserving D340(2), completed and verified before attachment operations become context entries); that fix must still be designed, reviewed, separately authorized, implemented and verified. U14 is limited to protected context windows (option A, owner, 2026-12-04); residual attachment paths outside context windows are handled under FU70, and future F20 controls on no-context `financial_requests` updates must be reviewed against F4's exception handler. This document does not change F11 or F4.
3. D340(8) verification in a newly created disposable environment (C7, approved only for the approved observational checks; FU70 baseline option D, for disposable verification only; section 12), including `pg_current_xact_id()` and `pg_current_xact_id_if_assigned()` inside AFTER triggers and inside F11's and F4's exception subtransactions; trigger-order and AFTER-trigger timing (S39, S40 are runtime-unverified); the lock interactions in section 7.4, including the W3 cross-request case (U15); and the default privileges of new tables.
4. The 4B design (context, staging schema, transaction identification, `operation_id` generation and consumer behaviour), since staging uses the same context (section 5.3 scope split; U16 to U20, guarantees B-1 to B-6).
5. The minimal registry design (U6, part of FU62) and the first-chain baseline reference (D27, FU38).
6. The 4D design, before the U3 chain-activation decision is taken. A draft (`docs/F20_4D_Serialization_Design.md`) incorporating B1, B2, B6 and B9 (owner, 2026-12-04) has been prepared and is pending review; its version-1 and D27 marker layouts were approved by the owner on 2026-12-04 (P3), meeting U3's gate, and U3 was then decided as a direction (option (a), through an inert deployment and one coordinated activation switch; section 12). The mutable `actor_user_id` foreign key (`ON DELETE SET NULL`, inventory gaps G3 and G4) must be resolved before production activation. Under option (a), production activation of sequence allocation and of the first protected hash version is one coordinated step; disposable-environment development and testing can come earlier, if separately authorized.
7. A decision on G12 (C1), so that verification suites expecting client inserts do not contradict the new writers.
8. FU14 resolution before new columns are exposed through generated types.
9. A rollout order in which the append function, the trigger changes, the entry-function changes, the replacement of direct paths (U2, U10) and the `NOT VALID` constraint land together or in a safe order (FU70). Under U2 (decided, option (ii)), the replacement trusted entry points for request creation, routing and ordinary edits must be delivered and verified before protected behaviour is activated, and no temporary exception to D311(3) is available.
10. Separately from 4A: the W3 specification, which must be authored to incorporate the decided U11 selection rules: reproducible selection for the committed state visible to each selection query (per-query snapshot), already-linked candidates continuing to consume selection slots (option A), and the decided ordering expressions for all three queries (section 12, U11). The owner decisions are made; a draft specification (`docs/F20_W3_Selection_Specification.md`) has been prepared and is pending review and approval.
11. For U15: a trusted server-side caller for each in-scope operation (W6, the pre-initialization amendment path, request creation under D271, and ordinary edits under D280 to D285). Each caller must preserve the SQLSTATE of database errors. **[Observed]** The current `recordApprovalDecision` wrapper keeps only the error message (`src/lib/workflow/record-approval-decision.ts:44-47`).
12. For U15 and U19: the 4C idempotency design and implementation, before uncertain outcomes can be reconciled. Until then, uncertain outcomes can only be reported.
13. For U15: decision U21b, the total retry deadline, to finalize the retry timing (U21a, the jitter ranges, is decided), and verification questions 22 to 30 (section 14). Decision U22 (decided) applies when the ordinary edit operation is implemented. U23 (decided) is a supplementary mitigation, independent of U15; it is not a prerequisite for U15's retry.

## 14. Verification questions for a future implementation phase

To be answered only in a newly created, disposable environment (D145(6), D236(5)), after separate authorization:

1. Do AFTER row triggers on `financial_requests` fire in name order and at statement end inside SECURITY DEFINER functions, as assumed in section 3.1?
2. Does a W4 decision on `main` produce the event order S39 describes, and a W6 amendment the order S40 describes?
3. Does `pg_current_xact_id_if_assigned()` return the same value in a trigger running inside F11's exception subtransaction as in the entry function?
4. Do two concurrent attachment inserts on one request deadlock if W2 takes the parent `FOR UPDATE` lock after the foreign-key `FOR KEY SHARE`?
5. Does taking the parent `FOR UPDATE` lock at the start of every entry function remove the deadlocks in question 4 and in section 7.3?
6. Does the head counter keep sequences gap-free under concurrent writers, rollbacks and retries?
7. Does a `CHECK … NOT VALID` constraint reject new rows that lack chain, sequence or operation identity while leaving historical rows untouched, and how does it interact with exceptional trusted paths?
8. Does every staged event get flushed before context deletion, and does any unflushed staged row cause the transaction to fail?
9. For each operation in section 5.4, does the stored sequence match the approved order, including several `record_linked` events and amendments before and after initialization?
10. Does F11 still record exactly the expected notifications once W6 makes a single genuine status write?
11. Does a recognized retry (4C) write no events and consume no positions?
12. Do chain freezes and successor transitions (D129, D150) serialize correctly against in-flight writers that hold staged events?
13. Do two concurrent operations holding `FOR UPDATE` on requests A and B, whose W3 links reference each other, deadlock as section 7.4 predicts, and how does PostgreSQL's deadlock detection resolve it (U15)?
14. Does F4's exception block, inside an attachment context window, trap errors that D340(2) requires to propagate (U14)?
15. Does a staged-row reference to its context, without cascading deletion, make context deletion fail while staged rows remain (S-5)?
16. Is an identity-column staging ordinal strictly increasing in staging order within one transaction (S-7)?
17. Can the creating transaction take `FOR UPDATE` on its own newly inserted request row, and is that row invisible to concurrent writers until commit (section 5.5)?
18. Does duplicate staging (S-6) raise and roll back as intended?
19. Does the transition continuity check (S-6) reject a duplicated transition while keeping a legitimate repeat of the same pair (for example A→B, B→A, A→B)?
20. Does a deadlock victim (section 9) leave no committed event, no consumed position, no head increment and no idempotency record, and does a caller-level retry with the same key then succeed or fail only for business reasons?
21. Which mechanism reliably confirms, before the flush, that the request row was inserted by this operation (B-4, U20)?
22. Does a deadlock inside an RPC reach the Supabase client through PostgREST as `error.code = '40P01'`, and with which HTTP status (U15)?
23. Does each PostgREST RPC call, through the pooler, run in its own transaction, so that every U15 retry is a new transaction (D340(8))?
24. Does a U15 retry of a deadlock victim succeed without duplicate events, links, notifications or amendments, and with no `record_linked` event for a link the other operation already created?
25. Can two link-pair inserts in opposite order deadlock on the `request_links` unique index alone, without any row lock (U23)?
26. Does a retried attempt commit a new `operation_id`, with no trace of the rolled-back attempt's identity (U19)?
27. After a commit whose response is lost, does a recognized retry recover the committed result and `operation_id` through the idempotency record (U19; 4C)?
28. Do three attempts with the U21a delays, plus deadlock detection time (`deadlock_timeout`), fit within the production server runtime limits, and what total deadline does that support (U21b)?
29. Does the Q13 scenario behave the same after the separate F19 and F11 changes (U7, U8)?
30. Can request creation take part in a deadlock cycle with a concurrent W6 on a request it links to? Section 7.4 predicts it can only wait.

### 14.1 Evidence status (disposable verification, 2026-12-03)

One limited, observational verification run was performed under the owner's authorization (C7). It used a newly created disposable container from the pinned image `ghcr.io/supabase/cli/postgres:17.11.0.018-r0@sha256:4f5cf9d03718b200df8c8e4735081eaa55a74d11dca848f5c8283203921e5751` (PostgreSQL 17.11), with no port or volume mappings, removed afterwards. The migration baseline was owner-approved Option D: all 20 `supabase/migrations`, then Drizzle `0001` and `0002`, without `0000`. Synthetic fixtures and temporary probe objects were used. No F20 design object was prototyped. The full report was delivered to the owner in the session; by the owner's instruction, no repository report was created. Results hold for that disposable database only.

| Question | Status | Evidence |
|---|---|---|
| 1 | Observed | AFTER triggers on `financial_requests` fired in name order (F11, W1, W3) on INSERT and UPDATE; trigger-written events preceded the calling function's next statement |
| 2 | Observed | S39 and S40 orders matched inventory sections 4.2.5 exactly; all events of one transaction shared `created_at` |
| 3 | Observed | `pg_current_xact_id_if_assigned()` inside F11's exception subtransaction, and inside a generic subtransaction, equalled the top-level transaction ID. With an injected notification failure, F11's handler caught the error and the W4 decision and its events committed without a notification (relevant to U8) |
| 7 | Observed, generic only | A `NOT VALID` check rejected new rows and updated historical rows, left untouched historical rows unchecked, and failed `VALIDATE` |
| 13 | Observed | Deadlock reproduced with forced interleaving (section 3.3) |
| 16 | Observed, generic | Identity ordinals strictly increased within each transaction; a rolled-back insert left a gap |
| 17 | Observed, generic | A transaction can lock its own newly inserted request row; other sessions cannot see it, and a concurrent insert of the same ID waits on the primary key |
| 20 | Partly observed | The deadlock victim left no committed changes. Retry with the same key was not tested |
| D340(8), partial | Observed (disposable only) | PostgreSQL 17.11 with `xid8` functions; all checked tables and functions owned by `postgres`; no checked function had a default ACL; `service_role` held EXECUTE on the checked functions (except `f19_guard_request_status`) and all table privileges on `workflow_events` and `financial_requests`; no deferrable triggers or constraints; W5 trigger inventory recorded. Not representative of hosted ownership or privileges |
| 4–6, 8–12, 14, 15, 18, 19, 21–30; PostgREST and pooler behaviour; `auth.uid()` under `service_role` | Not tested | Need proposed production objects, corrected W6, attachment context entries, PostgREST, 4B or 4C, or further authorization |
