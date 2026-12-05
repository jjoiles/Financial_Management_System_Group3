# F20 W3 Selection Specification

**Status:** Draft for review. This document records the owner-approved U11 selection rules (2026-12-03) and specifies W3 link selection on that basis. It is not an approved implementation plan, and it authorizes no implementation, migration, verification or database access. It creates or changes no decision (D1 to D340), follow-up (FU1 to FU71) or U-item.
**Scope:** W3 link selection only: which related requests `f6_link_related_requests` selects as link candidates. It does not cover event content, event ordering or link dismissal. It does not independently define or decide link-row insertion-order policy; it records and incorporates the already-approved U23 requirements that a future implementation must satisfy (sections 3, 6 and 8).
**Sources:** `docs/F20_Event_Ordering_Design.md` (cited as "design"), `docs/F20_Audit_Event_Inventory.md` (cited as "inventory") and `supabase/migrations/20261015140000_f6_automated_record_linking.sql` (cited as "F6"), as present in the working tree on 2026-12-03.

Labels used throughout:

| Label | Meaning |
|---|---|
| **[Approved]** | An owner decision recorded in design section 12 (U-items) or an approved D-number in inventory section 8.1 |
| **[Observed]** | A fact read from source. Not run. Runtime behaviour is marked *runtime-unverified* where it depends on PostgreSQL or the platform |
| **[Specified]** | A rule this draft states in order to apply an approved decision. It adds no new policy and is subject to review |
| **[Example]** | Illustrative only; not a rule |
| **[Unresolved]** | Not decided by any source; left open |

## 1. Purpose and scope

W3 (`public.f6_add_link`, called by `public.f6_link_related_requests`) creates related-request links and writes a `record_linked` event for each new link (inventory §3.3, §3.7 W3). This document specifies how W3 *selects* the candidate requests to link, so that the selected set is reproducible as required by U11.

In scope:

- the three selection queries (`same_grant`, `same_program`, `possible_duplicate`), their matching criteria and limits;
- the deterministic ordering applied before each limit;
- how already-linked candidates are treated;
- what "reproducible" means for these queries.

Out of scope, each governed elsewhere:

- the order of staged `record_linked` audit events (U4, design §5.4);
- the physical insertion order of `request_links` rows (U23, design §9);
- deadlock retry (U15, design §9);
- `record_linked` content, actor and provenance (FU26, FU53, FU65);
- link dismissal and its audit coverage (D211);
- whether W3 runs at all on a path without a trusted context (U2, design §8.6).

U11 is outside FU64-4A (design §12, U11). This document does not change that.

## 2. Authority and relationship to approved decisions

| Decision | Source | What it governs here |
|---|---|---|
| **U11** principle **[Approved]** | design §12, U11 | W3 must select a reproducible set of links for the same committed database state. Not a guarantee across different states or over time. Existing matching criteria, filters and limits preserved |
| **U11** option A **[Approved]** | design §12, U11 | Already-linked candidates continue to consume selection slots; no exclusion check against `request_links` before the limits |
| **U11** ordering **[Approved]** | design §12, U11 | The exact ordering expression for each query (section 5) |
| **U11** snapshot **[Approved]** | design §12, U11 | Reproducibility is evaluated per selection query's committed statement snapshot (section 7) |
| **U4** **[Approved]** | design §5.4; §12, U4 | Order of staged `record_linked` events. Not affected by selection order |
| **U23** **[Approved]** | design §9, U23 items 1–7; §12, U23 | Physical `request_links` insertion order. Not affected by selection order |
| **U15** **[Approved]** | design §9; §12, U15 | Retry of `40P01` as a new transaction per attempt |
| **U22** **[Approved]** | design §9; §12, U22 | `department` written by ordinary edits only when it changes |
| **U2** **[Approved]** | design §8.6; §12, U2 | W1 and W3 fail closed without a trusted context once protected behaviour is activated |
| **D211** **[Approved]** | inventory §8.1, D211 | Relationship changes need audit coverage; current W3 behaviour is an observed fact, not an approved design; link dismissal currently writes no event |
| **D312** **[Approved]** | inventory §8.1, D312 | Synchronous `record_linked` events share their causing operation's identity; which W3 invocations are in scope remains open (D312(8)) |

Where this document and design §12 differ, design §12 prevails.

## 3. Current W3 selection behavior

**[Observed]** F6:194-252. The following describes the current implementation, not the required future implementation architecture (see the end of this section and section 8). `f6_link_related_requests` is an AFTER INSERT OR UPDATE OF `grant_number`, `university_program`, `amount`, `department`, `funding_source` row trigger on `financial_requests` (F6:249-252; design §3.1). It runs three selection loops in this order and calls `f6_add_link(NEW.id, other.id, <link type>, <reason>)` for each selected row:

1. `same_grant` (F6:204-213), only when `NEW.grant_number IS NOT NULL`;
2. `same_program` (F6:216-225), only when `NEW.university_program IS NOT NULL`;
3. `possible_duplicate` (F6:227-242), always.

**[Observed]** `f6_add_link` (F6:165-192) inserts the two directional rows (`_a`, `_b`) and (`_b`, `_a`) with `ON CONFLICT ON CONSTRAINT request_links_unique DO NOTHING` (F6:176-178), and writes a `record_linked` event for `_a` only when at least one row was inserted (F6:179-190; inventory §3.7 W3 row 10).

**[Observed]** `request_links_unique` is UNIQUE (`request_id`, `linked_request_id`, `link_type`) (F6:130). `link_type` is limited by CHECK to `same_grant`, `same_program`, `possible_duplicate` (F6:126). Self-links are rejected (F6:129).

**[Observed]** Current ordering (design §3.3; inventory §3.3):

- `same_grant` and `same_program`: `ORDER BY created_at DESC LIMIT 25` (F6:208, F6:220). Not a total order: rows tied on `created_at` across the limit boundary can be selected either way.
- `possible_duplicate`: no `ORDER BY`, `LIMIT 10` (F6:238). When more than 10 rows match, an arbitrary 10 are selected.

**[Observed]** Columns used by ordering:

- `financial_requests.id`: `UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY` (base migration `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:26`).
- `financial_requests.created_at`: `TIMESTAMPTZ NOT NULL` (same file); since S1, assigned `now()` on insert and immutable afterwards (`20261119120100_f19_5_4_1_security_hardening.sql:62-93`). `now()` is the transaction start time, so requests inserted in one transaction share `created_at`.

This document specifies changes only to the ordering of the selection queries (section 5). Everything else in this section stays as observed.

**[Approved]** Required future architecture (U23 item 3 for collection; items 1, 2 and 6 and the item 7 tie-break for canonical ordering, design §9; section 8). In the current implementation each selected candidate is inserted inside its selection loop. A future implementation must instead:

1. complete all three selection queries and collect the complete selected set;
2. apply U23's approved canonical physical insertion ordering to that complete set;
3. perform physical link insertion in that canonical order.

This does not change U11's selection ordering or limits (sections 4 and 5).

## 4. Matching criteria and limits

**[Approved]** U11: the existing matching criteria, filters and limits are preserved unchanged. No new criteria or filters are introduced.

| Query | Link type | Runs when | Matching filters (unchanged; F6 source) | Ordering before the limit (approved, section 5) | Limit |
|---|---|---|---|---|---|
| Same grant | `same_grant` | `NEW.grant_number IS NOT NULL` | `id <> NEW.id AND lower(grant_number) = lower(NEW.grant_number)` (F6:207) | `created_at DESC, id ASC` | 25 |
| Same program | `same_program` | `NEW.university_program IS NOT NULL` | `id <> NEW.id AND lower(university_program) = lower(NEW.university_program)` (F6:219) | `created_at DESC, id ASC` | 25 |
| Possible duplicate | `possible_duplicate` | always | `id <> NEW.id AND user_id = NEW.user_id AND lower(department) = lower(NEW.department) AND funding_source = NEW.funding_source AND amount = NEW.amount AND status <> 'rejected' AND created_at BETWEEN NEW.created_at - interval '7 days' AND NEW.created_at + interval '7 days'` (F6:231-237) | `ABS(EXTRACT(EPOCH FROM (created_at - NEW.created_at))) ASC, created_at DESC, id ASC` | 10 |

**[Observed]** Consequences of the unchanged filters, recorded for clarity rather than as new rules:

- Same-grant and same-program matching has no owner or status filter, so it can link requests of different users (inventory §3.3, "Concerns").
- If `NEW.department` is NULL, `lower(department) = lower(NEW.department)` is never true, so no possible duplicate is selected (SQL NULL semantics).
- On UPDATE, `NEW.created_at` is the request's original, immutable creation time, so the ±7-day window does not move.

## 5. Deterministic selection ordering

**[Approved]** U11 ordering, 2026-12-03. Each query applies its ordering before its existing limit:

```sql
-- same_grant
ORDER BY created_at DESC, id ASC
LIMIT 25

-- same_program
ORDER BY created_at DESC, id ASC
LIMIT 25

-- possible_duplicate
ORDER BY ABS(EXTRACT(EPOCH FROM (created_at - NEW.created_at))) ASC, created_at DESC, id ASC
LIMIT 10
```

**[Approved]** For every query:

1. `id` is compared using PostgreSQL's native `uuid` ordering. UUIDs are never converted to text or any other representation for comparison.
2. The ordering is a total order before the limit is applied.
3. The unique, non-null request ID resolves any remaining ties.

**[Specified]** Why the order is total: `created_at` is `NOT NULL` and `id` is the `NOT NULL` primary key, so no two distinct candidates compare equal on the final key, and no `NULLS FIRST`/`NULLS LAST` behaviour is involved. For `possible_duplicate`, the distance expression is derived from two non-null timestamps and is therefore non-null.

**[Specified]** Meaning of each key:

- `created_at DESC` (`same_grant`, `same_program`): the primary key already used today (F6:208, F6:220). Most recent matches first. Retained so that only tie cases change.
- `ABS(EXTRACT(EPOCH FROM (created_at - NEW.created_at))) ASC` (`possible_duplicate`): candidates closest in creation time to the triggering request first.
- `created_at DESC` (`possible_duplicate`, second key): among candidates equally distant before and after the triggering request, the later one first.
- `id ASC`: final tie-breaker. Arbitrary but stable among otherwise equal candidates. Consistent with the native-`uuid` comparison used by U4 rule 2 (design §5.4) and U23 item 6 (design §9).

**[Specified]** Behaviour change relative to today: for `same_grant` and `same_program`, only the choice among rows tied on `created_at` at the limit boundary changes, from arbitrary to fixed. For `possible_duplicate`, the choice of which 10 rows are selected when more than 10 match changes from arbitrary to nearest-in-time.

**[Unresolved]** The SQL text, function structure and placement of these expressions in an implementation. This document specifies the ordering only.

## 6. Already-linked candidate handling

**[Approved]** U11 option A, 2026-12-03:

1. Already-linked candidates continue to consume selection slots.
2. No exclusion check against `request_links` is added before the limits are applied.
3. Each selected candidate is passed to `f6_add_link`. Existing rows are handled by the existing `ON CONFLICT DO NOTHING` behaviour (F6:176-178).
4. The existing limit semantics are preserved: up to 25 matching candidates for `same_grant`, up to 25 for `same_program`, up to 10 for `possible_duplicate`.

**[Observed]** Consequences under the existing `f6_add_link` logic (F6:176-190):

- both directional rows already exist for that link type: nothing is inserted and no `record_linked` event is written;
- only one directional row exists (for example, after one row was deleted under the "Reviewers can dismiss links" policy, F6:158-162): one row is inserted and an event is written;
- the same pair is already linked under a different link type: uniqueness includes `link_type` (F6:130), so the link for this type is new.

**[Approved]** Direction order under U23 item 1 (design §9). The current `f6_add_link` inserts the `NEW.id` direction first, `VALUES (_a, _b, …), (_b, _a, …)` (F6:176-177), regardless of UUID ordering. U23 requires the smaller-UUID-to-larger-UUID direction first. U11's candidate selection and selection-slot behaviour above are unchanged, and selected candidates continue to pass through the approved link-creation path. The caller or `f6_add_link` must be adapted so that physical insertion follows U23's canonical direction and pair ordering (section 3). This is an already-approved design constraint, not implementation authorization; the implementation mechanics are not chosen here.

**[Approved]** D211(7): the existing W3 behaviour is an observed implementation fact, not an approved design requirement; reviewer dismissal of a link currently writes no event. This document does not change that. A dismissed link can be selected and recreated by a later W3 firing if it is again among the selected candidates. This document neither prevents nor requires that.

## 7. Snapshot and reproducibility semantics

**[Approved]** U11 snapshot consistency, 2026-12-03:

- Reproducibility is evaluated against the committed statement snapshot visible to each individual selection query.
- The three selection queries need not share one common snapshot.
- A concurrent commit between separate queries may be visible to a later query. This is permitted and does not violate the reproducibility requirement.
- This is not a guarantee of identical results across different database states or over time.

**[Specified]** The resulting guarantee: given the same triggering row values and the same set of rows visible to a selection query, that query selects the same candidates in the same order. This follows from the total order in section 5.

**[Specified]** What the guarantee does not cover:

- a later firing after other requests were created, updated or committed;
- a U15 retry, which is a new transaction against the state visible to that attempt;
- requests in uncommitted concurrent transactions, which are not visible;
- a request committed later by a transaction that started earlier. Its `created_at` is that transaction's start time, so it can appear "in the past" relative to requests already seen.

**[Observed]** None of the selection queries reads `request_links` (F6:204-242). The rows a firing inserts into `request_links` therefore do not affect what its later selection queries select.

**[Unresolved]** Runtime confirmation that each selection statement in the PL/pgSQL trigger function takes its own snapshot under the isolation level used by the trusted entry points, and what that isolation level is for PostgREST transactions. Both are platform behaviours listed under D340(8) as verification prerequisites (design §2). See section 11.

## 8. Interaction with U4, U23, U15, U22 and D211

| Item | Responsibility | Relationship to selection |
|---|---|---|
| **U11** | Which candidates W3 selects | This document |
| **U4** | Order of staged `record_linked` events: link-type rank, then linked request ID by native `uuid` ordering; no staging-ordinal fallback (design §5.4) | Applies to whatever links were created from the selected set. Selection order does not determine event order |
| **U23** | Physical `request_links` insertion order: collect the complete selected set, sort by normalized pair (native `uuid`), then link-type rank, smaller-to-larger direction first; unranked link type fails closed (design §9, items 1–7) | Takes the selected set as its input and re-sorts it. Selection order does not determine insertion order |
| **U15** | Retry of `40P01` only, at most three attempts, each a new transaction (design §9) | Each attempt re-runs selection against the state visible to it and may select a different set. Each attempt is reproducible for its own state |
| **U22** | Ordinary edits write `department` only when its value changes (design §9) | Reduces W3 firings caused by an unchanged `department`. Does not change selection when W3 fires. W6 still sets four of the five W3 trigger columns (`amount`, `funding_source`, `grant_number`, `university_program`; not `department`) on every amendment, so W3 fires on every amendment (design §3.5) |
| **D211** | Audit coverage for relationship changes; dismissal currently writes no event (inventory §8.1) | Unchanged. See section 6 |
| **U2** | W1 and W3 fail closed without a trusted context once protected behaviour is activated (design §8.6) | Decides whether W3 runs; this document applies whenever it does |

**[Specified]** Selection order, event order (U4) and insertion order (U23) are three independent orderings. None is derived from another, and none may be substituted for another.

## 9. Transaction behavior and error handling

**[Observed]** W3 runs inside the triggering statement's transaction. An exception aborts the triggering statement, so the request insert or update does not commit (inventory §3.7 W3 rows 9 and 11; row 11 needs runtime testing).

**[Approved]** Related rules that apply to the selected set, unchanged by this document:

- U23: if a selected link has a link type without an approved U4 rank, insertion ordering fails closed (design §9, U23 item 7).
- U4 rule 5: a link type without an approved rank fails closed in event ordering (design §5.4).
- U4 rule 4 and S-6: an identical (`link_type`, `linked_request_id`) within one context is a duplicate and fails closed (design §5.3, §5.4).
- U2: on a path that requires a trusted context, W3 fails closed without one once protected behaviour is activated (design §8.6).
- U15: a deadlock victim rolls back completely and is retried only by the trusted server-side caller (design §9).

**[Specified]** Selection itself introduces no new error condition. A query that finds no candidates selects nothing.

**[Observed]** The `request_links` CHECK constraint (F6:126) admits only the three ranked link types. The fail-closed rules above therefore cannot be triggered by the current schema. They would apply only if another link type were introduced, which requires updating U4 (design §5.4, rule 5).

## 10. Examples and edge cases

All examples are **[Example]**. UUIDs are shortened; in each, they differ in their first byte, so native `uuid` order matches the order shown.

**Ties at the limit (`same_grant`).** 27 requests match. Ranked by `created_at DESC`, positions 24 to 27 share one `created_at` (they were inserted in one transaction), with IDs `9c…`, `1f…`, `e4…`, `03…`. Ordered by `id ASC` within the tie: `03…`, `1f…`, `9c…`, `e4…`. Positions 24 and 25 go to `03…` and `1f…`; `9c…` and `e4…` are not selected. Today either pair could be selected.

**Nearest in time (`possible_duplicate`).** The triggering request has `created_at` 2026-11-10 12:00:00. Matching candidates:

| Candidate | `created_at` | Distance (seconds) |
|---|---|---|
| P1 | 2026-11-10 11:00:00 | 3600 |
| P2 | 2026-11-10 13:00:00 | 3600 |
| P3 | 2026-11-09 12:00:00 | 86400 |
| P4 | 2026-11-12 12:00:00 | 172800 |

Order: P2 (3600, later), P1 (3600, earlier), P3, P4. P1 and P2 tie on distance; `created_at DESC` puts P2 first. If more than 10 candidates matched, the 10 nearest would be selected, with `id ASC` breaking any remaining tie.

**Repeat firing against the same visible state.** A second firing selects the same candidates. Under option A, all of them are already linked, so `ON CONFLICT DO NOTHING` inserts nothing and no `record_linked` event is written.

**Already-linked candidates consume slots.** 30 requests share the grant, and the 25 most recent are already linked. A re-firing selects those same 25 and creates nothing. The 5 older matches are not selected by this firing.

**Same candidate under two link types.** Request B matches on grant and on program. It is selected by both queries, independently, and can produce one link and one event per type.

**Concurrent change between queries.** Request C, sharing the program, commits after the `same_grant` query ran but before the `same_program` query. The `same_program` query may select C. This is permitted (section 7).

**Retry after deadlock.** Attempt 1 is a deadlock victim and rolls back. Attempt 2 runs after a U21a delay, sees newly committed requests and links, and may select a different set. Links already committed by the surviving transaction produce no second event for attempt 2 (design §14, question 24, unverified).

## 11. Verification requirements

These are requirements for a future verification phase. They are to be run only in a newly created disposable environment (D145(6)) after separate authorization. They are numbered locally (V1 to V11) and are not design §14 questions.

| # | What must be shown |
|---|---|
| V1 | With several `same_grant` or `same_program` candidates tied on `created_at` across the limit, the selected set is fixed by `id ASC` and repeats across runs on the same state |
| V2 | With more than 10 `possible_duplicate` candidates, the 10 selected are the nearest by absolute distance, with equal distances resolved by `created_at DESC`, then `id ASC` |
| V3 | `id` comparison uses native `uuid` ordering and involves no conversion of UUIDs to text or any other representation |
| V4 | Matching filters and limits are semantically identical to the approved F6 matching filters and limits, apart from the approved ordering clauses; the surrounding SQL structure may change for the approved collect-then-insert architecture |
| V5 | No query reads `request_links`; already-linked candidates still occupy slots (option A) |
| V6 | A repeat firing on an unchanged state inserts no rows and writes no `record_linked` event |
| V7 | Each selection statement in the trigger function observes its own statement snapshot under the isolation level actually used, and a commit between statements can be seen by a later statement (section 7, D340(8)) |
| V8 | The complete selected set is collected before any physical insertion; U23's canonical ordering determines the physical `request_links` insertion order; U4 independently determines the staged audit-event order; and permuting the order in which candidates are selected, with the selected set unchanged, changes neither the final canonical insertion order nor the audit-event order (relates to design §14, question 9) |
| V9 | A U15 retry selects against its own visible state and creates no duplicate links or events (design §14, question 24) |
| V10 | A dismissed link can be recreated by a later firing only if it is again selected; no event is written for the dismissal itself (D211(7), observed behaviour) |
| V11 | With `NEW.department` NULL, no `possible_duplicate` candidate is selected (section 4, observed consequence) |

## 12. Explicit non-goals and unresolved dependencies

**Non-goals.** This document does not:

- change matching criteria, filters or limits;
- exclude already-linked candidates;
- define `record_linked` content, actor or provenance (FU26, FU53, FU65);
- define event order (U4) or insertion order (U23);
- add or change link dismissal behaviour or its audit coverage (D211);
- decide whether every current W3 invocation is in scope (D312(8));
- authorize implementation, migration or verification.

**Unresolved dependencies [Unresolved]:**

| Item | Why it matters here | Source |
|---|---|---|
| Implementation mechanics: exact SQL text, data structures, function organization, and how the approved collection and canonical sorting are carried out | Needed before implementation. Collecting the complete selected set before physical insertion, and sorting it by U23's approved rules before inserting, are already approved (U23 item 3 for collection; items 1, 2 and 6 and the item 7 tie-break for canonical ordering; section 3); only the mechanics are open | design §9, U23; §13 |
| Snapshot behaviour of trigger statements and the PostgREST isolation level | Confirms the section 7 semantics at runtime | D340(8); design §2 |
| Which W3 invocations are in scope | Determines where this selection runs as part of a protected operation | D312(8); FU64, FU70 |
| Trusted entry points for request creation, routing and ordinary edits | Under U2, needed before protected behaviour is activated | design §8.6; U10 |
| Ordering of any additional ordinary-edit consequences | Affects where `record_linked` sits in ordinary edits beyond rank 1 | U5 part B, design §5.4 |
| Whether `department` should be protected after initialization | A permitted `department` edit still fires W3 | inventory §3.7 W3 row 2 |
| Event coverage for link dismissal and for the linked request | Relationship-change coverage | D211(8); inventory §4.2.4 `record_linked` |
