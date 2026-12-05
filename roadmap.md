# Issue #12 — F12

- [x] Add composed request search, filtering, and sorting with tests.
- [x] Repair restricted authorization helper execution without widening row access.
- [x] Distinguish access failures from empty lists; preserve owned prototype requests.
- [x] Verify tests, preview, automatic TypeScript and production checks; commit on the feature branch.
- [x] Verify using the existing Requester session only; do not create accounts or elevate access.

Verification limits: the existing Requester session returns no backend requests; populated-list ordering is covered by automated fixtures rather than elevated-access browser tests. Optional F16 approval-stage tables are not installed on this backend and remain outside F12.

# Issue #23 — F23

- [x] Add a guarded CSV download of the visible F12 request results, preserving displayed section/sort order.
- [x] Provide explicit manual-sharing feedback without sending data or simulating delivery.
- [x] Test CSV escaping, ordering, empty results, access denial, and downloads; verify automatic checks.
- [x] Document changed files and limitations; commit on the current feature branch without merging.

# Issue #11 — F11

- [x] Add persisted, owner-only status notifications; preserve request authorization and F12/F23.
- [x] Replace sample bell notifications with private updates and safe request links.
- [x] Add focused service tests and rollback-only database integration assertions.
- [x] Verify existing Requester submission/alert/link/read flow, automatic checks, and documentation; commit on the F11 branch.
- [ ] Execute full database UPDATE/failure-injection integration suite — blocked by sandbox UPDATE/ALTER/SET ROLE privileges; do not elevate.

# Issue #9 — F9

- [x] Inspect status persistence, access, F11, F12, F23, and live-update publication availability.
- [x] Add identity-scoped automatic tracking checks without database changes; user approved the polling alternative.
- [x] Test status refresh, cleanup, errors, reconnection, authorization, and preserved list behavior.
- [x] Verify preview and automatic checks; document limitations and commit on the F9 branch without merging.
## Auth signup recovery (fix/auth-signup-recovery)
- [x] Resend confirmation, unconfirmed-email message, forgot/reset password, no prefilled data, no signup profile write, tests
- [x] Constraint: no third-party email service (Resend) — use built-in account emails only

# Issue #10 — F10

- [x] Inspect available isolated test options and prepare the setup/production approval plan.
- [x] Create one F10 isolated verification draft; platform inventory confirms its own test database, ready and separate from live.
- [ ] Confirm empty request/user inventories and source/target evidence inside the draft's own chat — blocked by current main-thread scope; no writes or testing authorized until next approval.

- [x] Complete code-only exact-role/AAL2 remediation, stale-event handling, expanded review-only SQL tests, and non-destructive recovery documentation.
- [x] Run the full suite and automatic checks; update the F10 report and commit without applying SQL or merging PR #205.

- [x] Inspect submission, routing, F11 notifications, request access, and hosted reviewer availability.
- [x] Obtain approval for application code/tests and unapplied SQL preparation only.
- [x] Implement reviewer alert application code, secure links, read/unread states, and unavailable-table handling; prepare generation/RLS SQL outside executable migration folders.
- [x] Run focused and full automated tests and inspect automatic checks; do not execute database integration changes.
- [x] Write the F10 verification report and commit on the current feature branch without merging.
- [x] Enable persisted reviewer delivery — F10 migration 0009 is live; real submission generated 12 private recipient alerts.
- [ ] Verify real signed-in reviewer delivery/read/link/privacy — persisted delivery passed; AAL2 reviewer bell/link/read and Under Review transition remain manual.

Production enablement is complete. Final two-account AAL2 interface verification is still required before F10/#128 can be marked Done.

# Final F9/F10/F11/F12 demonstration readiness
- [x] Allow administrator accounts to switch to requester view without changing roles; 69 focused tests passed and signed-in desktop/narrow-screen switch and return verified.
- [x] Restore administrator status controls without requiring unavailable approval-stage data.
- [x] Enforce valid transitions, MFA, and no self-review in the live database.
- [x] Preserve administrator submission, My Requests, notifications, and administrative views.
- [x] Run focused and full regression tests; verify database persistence and notification generation.
- [x] Publish commit 7ca9bf4; verify public/deployment signals and available browser checks; update reports/demo instructions. Signed-in AAL2 published verification remains manual.

# Administrator self-review and Start Review authentication
- [x] Allow administrator self-review without extending requester permissions.
- [x] Replace the database guard with the narrowly scoped Start Review exemption and explicit self-action audit evidence.
- [x] Run full regression/basic security checks and real signed-in self-review, AAL1 denials, F10/F11 persistence and F9/F12 checks.
- [ ] Verify AAL2 self-approval and live requester-denial checks — available session is AAL1; disposable-account creation was declined.
- [x] Document exact same-account demo steps and verification limitations.
- [ ] Publish after mandatory real-account verification — held, not claimed complete.
