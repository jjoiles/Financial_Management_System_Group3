# Module 13 — Release Candidate Submission

**Project:** Financial Request Management System (FinReq)  
**Team:** Group 3  
**Prepared by:** Nylah Rogers  
**Assessment date:** November 30, 2026  
**Proposed candidate label:** RC-0.1.0 (proposed; no Git tag or production release created)  
**Disposition:** **NO-GO for production deployment — remediation and sign-off required**

## 1. Executive summary

Module 13 requires a feature freeze, resolution of critical bugs, and finalized documentation before preparing a production-ready release candidate.

The repository is at a documentation and release-preparation checkpoint. This report records the current implementation baseline, identifies the conditions that must be met before release, and documents the user-facing materials created for the candidate.

The current snapshot is **not production-approved**. CI cannot complete because dependency installation fails at `npm ci`; the root `.env` file is tracked on `main`; audit-log immutability/privacy work remains open; reporting still contains mock/fixed values; and final live-site verification (#242) has not been signed off.

This submission is therefore a **release-candidate readiness package**, not a claim that a production release has passed.

## 2. Feature-freeze policy

From this checkpoint forward, the team should accept only:
- Critical security, data-integrity, or data-loss fixes.
- Release-blocking build, dependency, test, or deployment fixes.
- Corrections needed to meet already-approved acceptance criteria.
- Documentation and operator-readiness updates.

Do not add new feature scope during the freeze. Any exception must be documented, prioritized by the team, and approved by the project owner. Non-essential feature PRs should remain outside the release candidate. This PR documents the proposed freeze policy; it does not technically lock the GitHub board, branch creation, or merge permissions. The project owner/team must ratify and communicate the freeze.

## 3. Baseline inspected

| Baseline item | Observed state |
|---|---|
| Repository | `jjoiles/Financial_Management_System_Group3` |
| Default branch | `main` |
| Main commit inspected | `7662ccc6dcddcf685e0d05786040d67ccd9c606a` |
| Automated test files | 47 Vitest test files in the repository tree |
| Database migrations | 19 migration files in the repository tree |
| CI workflow | `.github/workflows/ci.yml` |
| CI stages | `npm ci`, `npm test`, `npm run lint:changed`, `npm run build` |
| Open PR at baseline | #353 — Module 12 progressive request-list rendering |
| Final live-site sign-off | Issue #242 remains open |

Counts describe the repository snapshot inspected; they do not prove that every test has passed or that every migration has been verified against the final hosted environment.

## 4. Implemented capabilities in the current baseline

The codebase includes:
- Supabase Auth with registration/sign-in, recovery, and TOTP MFA support.
- Role-based request and approval workflows.
- Funding-source-aware financial request submission and validation.
- Attachment validation and Supabase Storage integration.
- Routing rules and approval-chain metadata.
- Approval-stage and SLA tracking.
- Request tracking and activity history.
- Role-aware analytics views and manual CSV export.
- Optional Power Automate workflow initialization.
- Vitest tests and a GitHub Actions pull-request workflow.
- Architecture documentation, risk inventory, feature verification documents, and local test-environment guidance.

These statements describe implemented code and documentation, not a production acceptance certificate.

## 5. Release blockers and risks

### RB-01 — Reproducible dependency installation / CI is blocked
**Severity:** Critical  
**Evidence:** The latest CI run for PR #353 failed during the `npm ci` dependency-install step. Its log reports missing package entries from `package-lock.json`, including platform-specific `@esbuild/*` packages, `esbuild`, `source-map`, and related dependencies. The test, changed-file lint, and build steps were skipped.  
**Impact:** The team cannot establish a clean, reproducible install or obtain CI evidence for the candidate.  
**Required action:** Regenerate the lockfile from a clean Node.js 22/npm environment, commit it, and prove `npm ci`, `npm test`, `npm run lint:changed`, and `npm run build` pass from a fresh checkout. Do not bypass the issue by silently substituting an unpinned install command for release verification.  
**Status:** Open.

### RB-02 — Tracked environment file on public main branch
**Severity:** High  
**Evidence:** The root `.env` file is tracked on `main`; `.gitignore` did not exclude it. The inspected file contains Supabase project URL/ID and publishable-key variables. No service-role key or Power Automate secret was identified in that file during this inspection.  
**Impact:** Environment-specific configuration is exposed in source history and new contributors may copy stale project settings. This is not proof that a privileged secret was exposed, but it is an avoidable configuration-hygiene risk.  
**Required action:** Remove `.env` from tracking, ignore `.env` and `.env.*`, retain only a placeholder `.env.example`, scan commit history for secrets, and rotate credentials if any true secret is discovered. Verify from a fresh clone.  
**Status:** Remediation prepared on the Module 13 documentation branch; not yet merged to `main`.

### RB-03 — Audit-log immutability and privacy incomplete
**Severity:** High / release blocker for an auditable financial workflow  
**Evidence:** F20 parent issue #20 and sub-issues #192–#204 remain open. They cover append-only protections, controlled event insertion, tampering/security monitoring, privacy classification, minimization/redaction, retention, role-based access, and testing.  
**Impact:** Audit records are central to accountability. Incomplete immutability or privacy controls could allow unauthorized or misleading records, or expose more personal/financial data than necessary.  
**Required action:** Complete the approved F20 integrity and privacy design; test UPDATE/DELETE/TRUNCATE and unauthorized INSERT protections with disposable databases; validate requester/reviewer/leadership/admin access; approve retention and historical-record handling.  
**Status:** Open.

### RB-04 — Analytics reporting accuracy is not release-grade
**Severity:** High where analytics may inform financial decisions  
**Evidence:** F17 issue #17 remains open. `src/routes/analytics.tsx` uses a mock-request fallback when no live request rows are returned, imports chart series from mock data, and displays a fixed “4.8 days” average-turnaround KPI.  
**Impact:** Demo/fallback numbers may be mistaken for current operational metrics.  
**Required action:** Complete F17 aggregation/data-source work, remove mock fallbacks for production reporting, define empty-data behavior, and reconcile metrics against approved database fixtures and expected calculations. Mark any non-live/demo visualization clearly until then.  
**Status:** Open.

### RB-05 — Final deployed-environment verification and sign-off incomplete
**Severity:** High  
**Evidence:** Issue #242 (“Complete live-site testing, sprint demo, and final verification sign-off”) remains open.  
**Impact:** Local tests do not prove the deployed domain, configured secrets, OAuth/MFA redirects, Supabase RLS/storage policies, browser behavior, or external integrations are correct.  
**Required action:** Run a documented end-to-end test in the intended release environment using authorized test accounts; verify requester and each elevated role; confirm routing, decisions, SLA, attachments, activity history, export, MFA, failure recovery, and deployed security settings; record results and owner approval.  
**Status:** Open.

### RB-06 — Power Automate live integration must be explicitly decided
**Severity:** Medium / deployment-dependent  
**Evidence:** F7 supports a simulated mode when `POWER_AUTOMATE_FLOW_URL` is unset. The code reports simulated mode rather than claiming an external flow was called.  
**Impact:** A release could be misunderstood as sending real reminders/approvals when the integration is not configured.  
**Required action:** Decide whether live Power Automate delivery is in release scope. If yes, configure server-side secrets and verify a real test flow. If no, document the limitation prominently and ensure stakeholders accept simulated mode.  
**Status:** Environment decision and live verification required.

### RB-07 — Security headers and final configuration hardening
**Severity:** Medium  
**Evidence:** Issue #129 for security headers in `wrangler.jsonc` remains open.  
**Impact:** Browser security controls may be incomplete in the deployed environment.  
**Required action:** Review and configure appropriate headers for the actual Cloudflare deployment, then verify response headers on the deployed site.  
**Status:** Open.

### RB-08 — Elevated-role and cross-browser manual checks remain
**Severity:** Medium  
**Evidence:** F12 issue #12 and F23 issue #23 are closed but retain unchecked manual verification notes: elevated-role datasets for request search/export and Safari/iOS download behavior if those devices are in scope.  
**Impact:** Automated/requester tests may not fully cover admin, reviewer, leadership, and supported browser differences.  
**Required action:** Complete the manual role matrix and supported-browser export checks, or explicitly define these devices as out of scope for the release.  
**Status:** Pending acceptance evidence.

## 6. Module 12 change disposition

PR #353 proposes progressive rendering of the request list, initially showing 50 rows and loading additional rows on demand. It is not merged in the inspected snapshot. Its first CI run failed before tests because of the dependency-install problem.

For the release candidate:
- Do not include PR #353 in the candidate until CI and browser checks pass.
- If the feature is not required for the frozen release scope, defer it to a post-release maintenance iteration.
- If included, verify search/filter/sort reset behavior, selection/detail dialogs, and CSV export of the full filtered dataset.

## 7. Feature freeze scope decision

| Feature / workstream | Release decision |
|---|---|
| Authentication, request submission, routing, tracking, approval stages, SLA | Retain; perform final environment regression |
| F12 search/filter/sort and F23 manual CSV export | Retain with elevated-role and browser verification |
| F17 analytics | Do not represent as authoritative until reporting accuracy is verified |
| F20 audit immutability/privacy | Block production sign-off until approved protections and tests are complete |
| F24 automated reminders/escalations | Defer unless explicitly approved and fully tested for this release |
| PR #353 progressive rendering | Defer until CI and browser checks pass |
| New feature requests | Frozen |

## 8. Documentation finalized in this candidate

- Root `README.md`: project overview, architecture map, environment variables, local development, checks, roles, security notes, and release warning.
- `docs/USER_GUIDE.md`: sign-in/MFA, request submission, attachment limits, tracking, review decisions, SLA, analytics/export, troubleshooting, and safe data handling.
- `.env.example`: placeholder-only local configuration template.
- `.gitignore`: ignores `.env` and `.env.*`, while allowing `.env.example`.
- Tracked `.env` removal: prepared on the Module 13 branch.
- This release-candidate submission and the existing architecture/risk/test documentation remain the release review references.

## 9. Go / no-go checklist

The release owner should not approve production deployment until every required item is checked:

- [ ] Module 13 documentation/environment PR reviewed and merged.
- [ ] Fresh clone does not contain a tracked `.env`; no secrets remain in history.
- [ ] `npm ci` succeeds from a clean Node.js 22 environment.
- [ ] `npm test` passes in CI.
- [ ] `npm run lint:changed` passes in CI.
- [ ] `npm run build` passes in CI.
- [ ] Release migrations apply to an isolated staging database and are reviewed for rollback/data impact.
- [ ] F20 audit integrity/privacy requirements and tests are accepted by the project owner.
- [ ] F17 reporting values are authoritative or the analytics capability is disabled/marked demo-only.
- [ ] Requester, reviewer, leadership, and admin access boundaries are tested in the target environment.
- [ ] MFA, recovery, attachment upload/download, CSV export, and workflow failure modes are verified.
- [ ] Power Automate live vs simulated behavior is explicitly accepted.
- [ ] Cloudflare environment, domain, secrets, OAuth redirects, security headers, and storage policies are verified.
- [ ] Issue #242 live-site verification and team sign-off are completed.
- [ ] Release version/tag, release notes, owner, and rollback plan are approved.

## 10. Deployment and rollback principles

No production deployment command or production domain is asserted in this document. Confirm the target Cloudflare account and environment with the deployment owner.

Before applying migrations or deploying:
1. Verify the target environment and credentials.
2. Back up the staging/production database according to the owner's procedure.
3. Apply migrations in staging and verify request, role, workflow, and audit invariants.
4. Run the full CI workflow and smoke tests.
5. Record the candidate commit and release owner approval.
6. Deploy only through the team's approved Cloudflare release process.
7. Monitor login, request submission, reviewer decisions, attachment access, workflow outcomes, and errors.

If a release causes incorrect authorization, request loss, workflow duplication, or audit-history defects, stop further rollout, preserve logs/evidence, and execute the team-approved rollback/forward-fix procedure. Do not casually reverse database migrations that could destroy request or audit data.

## 11. Final assessment

**Release decision: NO-GO for production as of November 30, 2026.**

The project has a substantial implemented workflow, a growing test suite, architecture documentation, and an active pull-request CI design. However, reproducible dependency installation, audit-log protections/privacy, production reporting accuracy, environment-file hygiene on `main`, and live-site sign-off remain unresolved. The Module 13 deliverables improve release documentation and prepare a configuration-hygiene fix, but they do not close those outstanding engineering and operational requirements.

A production release may be reconsidered only after the checklist in Section 9 is completed and the project owner records explicit approval.
