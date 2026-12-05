# Final F9/F10/F11/F12 Demonstration Verification

Date: 2026-12-05 UTC  
Target: https://acad-request-hub.lovable.app

## Root cause and correction

Administrator approval controls previously required an active optional approval-stage record. The live database does not contain that optional stage infrastructure, so the controls were hidden. The request detail now provides persistent status management without requiring stage data:

- Submitted → Start Review → Under Review.
- Under Review → Approve Request or Reject Request.
- Approved/Rejected → Mark Completed.
- A stage-backed Under Review request retains the existing reviewer-comment/decision path.
- Administrators can use New Request and My Requests with the same account and retain All Requests, notifications, analytics, filters, sorting, and search.
- An administrator who submitted a request sees an independent-review notice and no status controls on that request.
- A live BEFORE UPDATE trigger enforces AAL2, reviewer authorization, independent review, and valid transitions for every signed-in status write. Expected-current-status matching prevents stale browser updates.
- The header now reports actual authenticator state instead of always claiming “2FA verified.” Its badge opens the reachable setup/verification screen.

## Completed evidence

### Automated and build checks

- Final full suite: **54 files, 1,578 passed, 12 skipped, 0 failed**.
- New status-management tests: **11 passed**.
- New live migration static checks: **9 passed**.
- New MFA access-state tests: **5 passed**.
- Focused F9/F10/F11/F12/RBAC/status suite: **138 passed**.
- Authentication/status/MFA focused suite: **36 passed**.
- Platform production builds reported **build OK**, latest observed at 2026-12-05 00:07:12 UTC.
- Security scanners reported no findings and were current: application MCP, database, and supply chain.

### Live database and signed-in browser checks

Using existing administrator `jhazjarret@gmail.com`; no account or role was created or changed:

- All Requests displayed the new Start Review control for another user's request.
- An attempted status write from the injected AAL1 session was denied with “Verify your authenticator app before changing request statuses.” The request remained Submitted. This verifies the mandatory MFA boundary, not a successful AAL2 transition.
- Submitted a real administrator-owned request: **FR-2026-CFOJU5**, $75.25, Department, Science.
- The request persisted in `financial_requests`, appeared in My Requests, and its request-number search returned one matching request.
- Opening that own request displayed the independent-review notice and zero Start Review/Approve controls.
- The authenticator badge changed to Set up 2FA and opened the authenticator setup screen.
- F11 persisted one Submitted alert for the administrator owner. The bell displayed it; mark-as-read succeeded and `read_at` was confirmed in the database.
- F10 persisted one Submitted event with outcome `delivered`, 12 recipients, exactly 12 saved alerts, and no duplicate recipients. AAL2 reviewer bell/read/link behavior remains manually required.
- F5 persisted the automatic `request_created` activity entry. Existing request FR-2026-950CHZ also displayed Linked Records and activity in the browser.
- F12 browser composition passed: request-number search + Submitted + Department + Amount High to Low displayed exactly one matching request. My Requests request-number search and counts also passed.
- F9 made two successful owner-scoped financial-request reads during a 33-second My Requests observation and displayed “Statuses up to date.” No manual refresh was used.
- No browser page errors occurred in the successful administrator submission, dual-role, F11, F12, or F9 checks.
- The existing request FR-2026-950CHZ was not changed by the denied AAL1 attempt. Existing accounts, roles, requests, and teammate features were not removed.

### Published deployment evidence

- Publish requested for commit `7ca9bf4` on main; https://acad-request-hub.lovable.app returned HTTP 200 and the public sign-in page rendered without page errors.
- The published main asset contains the corrected Set up 2FA / authenticator-setup controls. The published RequestDetailDialog chunk contains Request Status Management, Start Review, and the independent-review safeguard.
- An unauthenticated POST to `/api/public/f56-recovery` returned HTTP 401, confirming the published recovery endpoint is present and protected.
- Signed-in published-URL automation was **not completed**: the sandbox's injected session works only on localhost and transferring it to the published origin returned to sign-in. No password or authenticator code was requested or used.

### Not executed / still manually required

- A successful AAL2 administrator Submitted → Under Review → Approved sequence was **not executed**: the available injected administrator session was AAL1 and no authenticator code is available to the agent.
- Consequently, the Under Review F10 event, changed-status F11 alerts, and F9 display of a genuinely changed persisted status remain **manual published-URL checks**.
- F10 reviewer bell visibility, secure View request link, read/unread persistence, and duplicate-free refresh require that same AAL2 administrator.
- Requester-only cross-account browser privacy must be checked with `jkayjoyles@gmail.com`; database RLS and owner scoping remain in place, but this turn used an administrator session.
- The submission confirmation warned that the optional external workflow could not be started. The request, F5 activity, F10 alerts, and F11 alert were saved successfully. External Power Automate delivery is not claimed as verified.

## Exact recording instructions

### Preparation — required for both accounts

1. Open https://acad-request-hub.lovable.app in a normal browser window for administrator **jkayjoiles@gmail.com**.
2. Open a private/incognito window for requester **jkayjoyles@gmail.com**. Do not use the same browser storage for both accounts.
3. Sign in each account. If the page shows **Set up authenticator app**, scan the QR code with Google/Microsoft Authenticator or enter the manual key, then enter the current six-digit code.
4. If an authenticator is already enrolled, enter its current six-digit code when prompted.
5. The administrator header must say **2FA verified** before F10 alerts or status changes can be accessed. If it says **Set up 2FA**, click that badge and complete setup.

### 1. Submit a request as an administrator

1. In the administrator window, click **New Request**.
2. Enter a valid Howard contact email ending in **@howard.edu**. The signed-in Gmail address can remain the account owner; the form's contact-email rule still requires a Howard address.
3. Complete Department, Amount, Funding source, Needed by, Priority, and Business justification. Department is required even if it was not automatically filled.
4. Click **Submit and trigger workflow** and record the generated FR number.
5. Click **View My Requests**. The new request appears under Pending Requests with Submitted status.
6. Search its FR number and open it. The message **Another administrator must review and change its status** proves self-review is blocked.
7. Keep this administrator window available for All Requests, the bell, F12 controls, and other administrator functions; no role switch or sign-out is needed.
8. If an external-workflow warning appears, the request is still saved. Continue with the in-app F9/F10/F11/F12 demonstration.

### 2. Demonstrate F10 reviewer notifications

1. In the requester window, click **New Request**, complete the form, submit it, and note the new FR number.
2. In the AAL2 administrator window, open the **Notifications** bell.
3. Under **Reviewer updates**, locate the new FR number with **Submitted** and **Unread**.
4. Click **View request**. All Requests must open the detail for that exact request.
5. Close the detail, reopen the bell, and mark the reviewer alert as read.
6. Refresh the page. The alert remains read and there must be only one alert for that request/event/recipient.
7. After Start Review below, a second reviewer event with **Under Review** is expected; it is a distinct workflow event, not a duplicate submission alert.

### 3. Change another user's Submitted request to Under Review, then Approved

1. In the administrator window, open **All Requests** and search the requester's FR number.
2. Click the matching request row.
3. Under **Request Status Management**, click **Start Review**.
4. Reopen the request after the list refreshes. Its status and workflow tracker show **Under Review**.
5. Click **Approve Request**. Reopen after refresh and confirm **Approved**.
6. Optionally click **Mark Completed** after approval to demonstrate the final workflow state.
7. Never use the administrator's own request for these actions; the app requires a different reviewer.

### 4. Demonstrate F11 requester notifications and F9 automatic tracking together

1. Before the administrator clicks Start Review, leave the requester's **My Requests** page open with the new request visible.
2. After the administrator starts review, do not refresh the requester page. Within 30 seconds, the card and tracker change to **Under Review** and the status text returns to **Statuses up to date**.
3. Open the requester's bell. The FR number has an **Under Review** requester alert.
4. Repeat for administrator approval: without refreshing, the requester view changes to **Approved** within 30 seconds and an **Approved** requester alert appears.
5. Open a requester alert with **View request** and confirm it opens the correct owned request. Mark it read and refresh to confirm the read state persists.

### 5. Demonstrate F12 filtering, sorting, and searching

1. In administrator **All Requests**, search by FR number, then by title, requester email, or department.
2. Combine search with a status filter and funding-source filter.
3. Try **Newest First**, **Oldest First**, **Amount High to Low**, and **Amount Low to High**. The visible rows reorder while the search/filter selections remain applied.
4. In either account's **My Requests**, search by title or FR number and use All, Submitted, Under Review, Approved, Rejected, and Completed chips. Counts and cards update together.

### 6. Requester privacy check required for #128

1. In the requester window, open **My Requests** and confirm every listed request belongs to `jkayjoyles@gmail.com`.
2. Open the bell and confirm no Reviewer updates section is available to this no-role requester.
3. Use an FR number belonging to a different account in a requester detail link. The app must report it unavailable/not yours rather than display details.
4. Confirm browser local storage contains only authentication/session data and no saved financial-request records.

## Tickets and subtasks

### Can move to Done now

- **#127** — browser-storage request fallback was already removed on main; current submission has no local request fallback.
- **F5 / Automated Data Logging** — live trigger plus real `request_created` activity verified.
- **F6 / Automated Record Linking** — live linking and Linked Records display verified.
- **#12 / F12** — automated rules plus signed-in composed search/filter/sort and My Requests search passed.

### Move to Done only after the AAL2 published-URL recording steps pass

- **#10 / F10 and both remaining verification subtasks** — submission generation is proven; reviewer bell/link/read/unread and Under Review generation must be observed.
- **#11 / F11** — Submitted alert/read persistence passed; Under Review and Approved status alerts must be observed.
- **#9 / F9** — automatic polling passed; genuine persisted Under Review and Approved display without refresh must be observed.
- **#128** — complete only after the two-account published-URL flow, requester privacy, notification links/read states, and local-storage checks all pass.

Do not mark #128 or the remaining F9/F10/F11 verification items Done from automated tests alone.

## Files changed for this correction

- `src/components/RequestDetailDialog.tsx` — persistent workflow controls, independent-review behavior, optional-stage compatibility.
- `src/lib/request-status-management.ts` — pure status/action/ownership rules and safe feedback mapping.
- `src/lib/request-status-data.ts` — concurrency-checked live status persistence through the existing browser client.
- `src/lib/request-status-management.test.ts` — 11 concrete workflow/dual-role tests.
- `src/lib/workflow/request-status-guard-migration.test.ts` — 9 security/transition migration checks.
- `src/lib/mfa-access.ts` and `.test.ts` — truthful authenticator state and reachable setup rule with 5 tests.
- `src/components/AppHeader.tsx` — actual MFA badge and setup link.
- `src/routes/login.tsx` — authenticator setup remains reachable after password sign-in.
- `drizzle/migrations/0010_admin_request_status_management.sql` — live caller-bound AAL2/role/self-review/transition trigger.
- Generated migration journal/snapshot — migration-tool bookkeeping only.
- `roadmap.md` and verification reports — evidence and remaining manual checks.
