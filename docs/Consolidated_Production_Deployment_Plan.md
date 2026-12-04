# Consolidated Production Deployment Plan (F5/F6, F10, #127, #128)

Status: PREPARED — awaiting one approval. No production changes have been made.
Prepared from main at d05a392 (includes F15 a827bb2, auth fixes, F10 code/PR #205).

## 1. Findings from read-only checks (2026-12-04)

| Item | Finding |
| --- | --- |
| #127 browser-storage fallback | Already removed on main by commit 30911b8 ("Remove prototype localStorage fallback (#106 part 2)"). No app code reads/writes browser storage for requests (only the generated auth session storage). No further correction needed. |
| Live database tables | financial_requests, profiles, request_attachments, requester_status_notifications, user_roles, workflow_events |
| Live triggers | Only F11 + updated_at triggers. No F5/F6 triggers; no F10 objects. |
| Live role records | **None** (0 rows in user_roles). No reviewer/admin exists, so F10 cannot notify anyone and #128 reviewer visibility cannot be shown. |
| Live requests | 5 (preserved; no backfill planned). |
| F5/F6 candidate | Draft branch commit a95dd25 (from verified b034626, test probes excluded): migrations 0003–0008, recovery route `/api/public/f56-recovery` (key-protected), activity/link UI. Verified in its own test DB. |
| F10 | Code merged on main; SQL is review-only in docs/f10/. **Never executed on any database** (F10 draft not run). |
| Teammate migrations in supabase/migrations (F20, F24) | Present in repo but not applied live. Out of scope; not touched. |
| Backup | Cannot be confirmed from the agent tools. Must be confirmed by the owner before step B. |

## 2. Production actions requiring ONE approval (in this order)

A. **Accept draft "F5/F6 Production Deployment Candidate"** (a95dd25). Brings migrations 0003–0008 + recovery route to main. Applies F5/F6 schema to the live database. Synthetic test data is NOT included (it lived only in the draft's test DB).
B. **Backup gate**: owner confirms a recent backup/export exists (or approves proceeding without one). Minimum fallback: CSV export of the 5 requests, profiles and notifications.
C. **Apply F10 migration** (owner chose: apply with smoke tests, no separate isolated test) to live as `0009_f10_reviewer_notifications` from docs/f10/reviewer-notifications.proposed.sql. Not isolation-tested — mitigated by: additive objects only, no change to existing tables/helpers/F11, and docs/f10/disablement-recovery.proposed.sql (disables trigger, keeps data).
D. **Assign real reviewer/admin roles** to named, existing teammate accounts (e-mails to be supplied by owner). Those accounts must enrol an authenticator app (AAL2) to see reviewer alerts.
E. **Recovery configuration**: add secret `F56_RECOVERY_SHARED_SECRET` (generated, never shown) and schedule the recovery job (every 5 minutes = 288 runs/day, or hourly = 24/day).
F. **Publish** the app.
G. **Post-deploy smoke tests** (below). Excluded: catch-up/backfill of the 5 old requests, test-only migrations, synthetic accounts.

## 3. Post-deployment verification (G)
1. Requester submits a new request → Activity shows "request created"; Linked Records shows profile/related requests.
2. Reviewer (AAL2) sees bell alert with request number + link; link opens the request; mark read works; no duplicate on refresh.
3. Reviewer moves request to Under Review/Approved → requester receives F11 alert; My Requests status updates within 30 s (F9).
4. Leadership-only or second requester account cannot see the other user's reviewer alerts or linked records.
5. /requests search, status/funding filters and 4 sort orders work (F12); CSV export matches view (F23).
6. Recovery route without key → rejected (401/403).
7. Full test suite + build pass.

## 4. Rollback
- F10: run docs/f10/disablement-recovery.proposed.sql (trigger off, data kept).
- F5/F6: disable the f5_/f6_ triggers and unschedule the recovery job; tables retained. Requests, roles and F11 alerts untouched.
- App: republish the previous version.

## 5. Ticket status
| Ticket | Can be marked Done now? |
| --- | --- |
| #127 browser-storage fallback | Yes — resolved by 30911b8 (verify on the published app after F). |
| F5 / F6 | After A, E, F and checks G1, G6. |
| F10 (#10) and its 2 subtasks | After C, D, F and check G2/G4. Not before — DB part never ran. |
| #128 end-to-end | After G1–G3 with a real reviewer. |
| F11, F12 | Already implemented; demo after F. |

## 6. Update 2026-12-04 22:15 UTC
- Roles (owner-requested, applied live): 12 accounts are admin; jkayjoyles@gmail.com has no role = regular requester (RLS limits it to its own requests and its own F11 alerts).
- Step D is therefore done. Demo reviewer: any admin account with an authenticator app enrolled (e.g. jkayjoiles@gmail.com).
- F10 SQL static check vs live schema: depends only on existing objects (financial_requests, request_status, app_role, has_role). Recipients = admins/reviewers with AAL2 → each new submission creates up to 12 alerts.
- #127: no change needed (removed in 30911b8).
- Backup: still not verifiable by the agent; owner must confirm via More → Database → Manage → Settings → Export data (or accept proceeding).
- Remaining for approval: A (accept F5/F6), B (backup), C (F10 migration), E (recovery key + job), F (publish), G (smoke tests).

## 7. Deployment log 2026-12-04 (after owner backup confirmation 08:34:53 UTC)
- B: backup confirmed by owner (~14 h old; role changes made later are not in it).
- A: F5/F6 candidate accepted; 5 F5/F6 triggers verified enabled live.
- C: F10 applied as 0009_f10_reviewer_notifications. Checked live: trigger enabled; functions owned by postgres; anon cannot read alerts or call retry; signed-in users cannot call internal delivery or insert alerts. Requests 5, roles 12, F11 alerts 5 preserved.
- E: F56_RECOVERY_SHARED_SECRET generated; managed schedule "f56-recovery" every 5 min (288 runs/day). Route accepts the shared secret or the managed schedule credential; unauthenticated/wrong-key calls return 401 (checked).
- Tests: 1553 passed, 12 skipped, 0 failed.
- F: publish requested. G (UI smoke tests as requester/admin with authenticator) must be run by account owners; agent has no credentials.
