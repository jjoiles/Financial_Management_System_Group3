# FinReq — Financial Request Management System

**Group:** Computer Science Group 3  
**Repository:** [jjoiles/Financial_Management_System_Group3](https://github.com/jjoiles/Financial_Management_System_Group3)  
**Release status:** Release candidate preparation only — **not approved for production deployment**

FinReq is a web application for submitting, routing, reviewing, and tracking university financial requests. It supports role-aware request workflows, approval-stage/SLA tracking, activity history, reporting views, and manual CSV export.

> **Release readiness notice (November 30, 2026):** The repository has unresolved release blockers. In particular, the pull-request CI workflow currently fails during `npm ci` because the committed lockfile is missing dependency entries; F20 audit immutability/privacy work and the final live-site verification sign-off remain open. Do not treat this repository snapshot as a production-approved release.

## What the system currently supports

- **Authentication:** Supabase Auth, account registration/sign-in, password recovery, and TOTP MFA support.
- **Request submission:** Financial request form with funding-source-specific validation and attachment checks.
- **Routing:** Application routing rules determine the initial approval queue and approval chain.
- **Review workflow:** Authorized reviewers and leadership users can inspect requests and record decisions.
- **Request tracking:** Requesters can view their own requests and status changes.
- **SLA tracking:** Approval-stage tracking and an SLA dashboard support monitoring due dates and overdue stages.
- **Activity history:** Workflow events and request activity are stored in the database.
- **Reporting:** Analytics views and manual CSV export are available to authorized roles. **The analytics feature is not a final source of operational financial metrics yet**; mock-data fallbacks and a fixed turnaround KPI remain and F17 is open.
- **Workflow integration:** Power Automate can be called when configured. If `POWER_AUTOMATE_FLOW_URL` is not set, the app reports simulated mode; that does not mean an external flow ran.

## Technology

- React 19 and TypeScript
- TanStack Start and TanStack Router
- Vite and Tailwind CSS
- Supabase Auth, PostgreSQL, Row Level Security, and Storage
- Vitest for automated tests
- GitHub Actions for pull-request CI
- Cloudflare/Wrangler configuration in `wrangler.jsonc`

## Repository guide

| Path | Purpose |
|---|---|
| `src/routes/` | Login, request submission, requests, tracking, analytics, and SLA pages |
| `src/components/` | Shared presentation components |
| `src/lib/` | Validation, RBAC, request services, routing, workflow, reporting, and notifications |
| `src/integrations/supabase/` | Supabase client and generated database types |
| `supabase/migrations/` | Database schema, policies, triggers, and workflow migrations |
| `docs/ARCHITECTURE.md` | Current architecture diagram and data-flow explanation |
| `docs/USER_GUIDE.md` | End-user workflow instructions |
| `docs/DEBT_AND_RISK.md` | Historical technical-debt and risk inventory |
| `docs/RELEASE_CANDIDATE_SUBMISSION.md` | Release-candidate readiness and go/no-go assessment |
| `docs/F14-TEST-ENVIRONMENT.md` | Isolated local Supabase/Docker test environment |
| `docs/AUTOMATED-TESTING.md` | Test, lint, build, and CI instructions |

## Requirements

- Node.js 22 (the current GitHub Actions workflow uses Node.js 22)
- npm
- Git
- Docker Desktop and Supabase CLI for local database testing
- Access to a Supabase project for hosted-environment use

## Environment configuration

1. Copy the safe template:
   ```bash
   cp .env.example .env.local
   ```
2. Replace placeholders with the values for your own development Supabase project.
3. Keep `.env.local`, `.dev.vars`, and all other local environment files out of Git.

### Variables

| Variable | Required | Use |
|---|---|---|
| `VITE_SUPABASE_URL` | Yes for browser build | Supabase project URL exposed to the browser |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Yes for browser build | Supabase publishable/anon key |
| `SUPABASE_URL` | Yes for server-side Supabase calls | Supabase project URL |
| `SUPABASE_PUBLISHABLE_KEY` | Yes for SSR client fallback | Supabase publishable/anon key |
| `SUPABASE_SERVICE_ROLE_KEY` | Only where privileged server operations require it | Server-only Supabase admin key; never prefix with `VITE_` |
| `POWER_AUTOMATE_FLOW_URL` | Optional | Enables the external Power Automate HTTP trigger; unset means simulated mode |
| `POWER_AUTOMATE_SHARED_SECRET` | Optional | HMAC signing secret for the Power Automate request |
| `APP_BASE_URL` | Optional | Adds a link back to the request in the workflow payload |

Never commit a real service-role key, Power Automate URL/secret, user password, or other credential. A publishable Supabase key is designed for client use, but project environment files should still not be committed.

## Install and run

The intended clean-install command is:

```bash
npm ci
```

**Current blocker:** CI attempts for [PR #353](https://github.com/jjoiles/Financial_Management_System_Group3/pull/353) and the Module 13 documentation [PR #354](https://github.com/jjoiles/Financial_Management_System_Group3/pull/354) failed in the dependency-install step. The npm log reports optional/platform package entries missing from `package-lock.json` (including `@esbuild/*`, `esbuild`, `source-map`, and related packages). The test, lint, and build steps were therefore skipped. The lockfile must be regenerated and validated from a clean Node 22 environment before a release can pass reproducible-install verification. Do not mark this check as passed until `npm ci` succeeds.

After dependencies install successfully:

```bash
npm run dev
```

Use the local URL printed by Vite.

## Local Supabase test environment

For isolated database and end-to-end testing, follow [docs/F14-TEST-ENVIRONMENT.md](docs/F14-TEST-ENVIRONMENT.md). The documented managed-stack sequence is:

```bash
npx supabase stack start --eager
npx supabase migration up
npx supabase status
```

Use local test accounts and fictional test requests. Confirm the target is the local stack before applying migrations or running SQL. Do not use production credentials or `--remote` for local verification.

## Quality checks

Run from the repository root:

```bash
npm test
npm run lint:changed
npm run lint
npm run build
npx tsc --noEmit
```

- `npm test` runs the Vitest suite.
- `npm run lint:changed` lints changed JS/TS files relative to the pull-request base branch; fetch the base branch first.
- `npm run lint` runs ESLint across the full repository and may report legacy findings in untouched files.
- `npm run build` creates the production build.
- `npx tsc --noEmit` runs a TypeScript check.

The current CI workflow (`.github/workflows/ci.yml`) runs `npm ci`, `npm test`, `npm run lint:changed`, and `npm run build` for pull requests targeting `main`. A successful local test run does not replace a successful CI run.

## User roles

The canonical database roles are:

- **Requester:** create requests and view/update only permitted own-request information.
- **Reviewer:** view requests across the system and record approval/rejection/return decisions.
- **Leadership:** review and oversee requests, SLA compliance, and permitted analytics.
- **Admin:** reviewer/analytics capabilities plus controlled role assignment.

The authoritative role/permission matrix is [docs/F21_RBAC_Role_Permission_Matrix.md](docs/F21_RBAC_Role_Permission_Matrix.md). Database Row Level Security (RLS) and grants are the data-access boundary; hiding a UI control is not a substitute for database authorization.

## User documentation

Start with [docs/USER_GUIDE.md](docs/USER_GUIDE.md) for sign-in, MFA, request submission, attachments, request tracking, review decisions, SLA monitoring, analytics, CSV export, and troubleshooting.

## Release and deployment notes

- This repository has Cloudflare/Wrangler configuration in `wrangler.jsonc`, but this README does not assert that a production deployment has passed validation.
- Confirm the actual Cloudflare account, environment bindings, domain, Supabase project, storage policies, OAuth redirect URLs, and secrets with the project maintainer before deployment.
- Confirm whether a real Power Automate flow is required in the target environment. Simulated mode is not external workflow delivery.
- Do not deploy until the release blockers in [docs/RELEASE_CANDIDATE_SUBMISSION.md](docs/RELEASE_CANDIDATE_SUBMISSION.md) are closed and the team records go/no-go approval.

## Related project

- [Repository](https://github.com/jjoiles/Financial_Management_System_Group3)
- [Open issues](https://github.com/jjoiles/Financial_Management_System_Group3/issues)
- [Open pull requests](https://github.com/jjoiles/Financial_Management_System_Group3/pulls)
