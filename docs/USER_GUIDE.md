# FinReq User Guide

**Project:** Financial Request Management System (FinReq)  
**Team:** Group 3  
**Audience:** Requesters, reviewers, leadership users, and administrators  
**Document status:** Draft user guide for the current release-candidate review

## 1. Purpose

FinReq supports the submission, routing, review, and tracking of university financial requests. It also provides approval-stage/SLA visibility, activity history, analytics views, and manual CSV export for authorized roles.

Recording an approval in FinReq is a workflow decision. It does not itself transfer funds or replace any separate university purchasing, finance, or payment process.

**Use synthetic test information until the team approves the production environment.**

## 2. Roles and access

The authoritative permission source is `src/lib/rbac.ts` and [F21_RBAC_Role_Permission_Matrix.md](F21_RBAC_Role_Permission_Matrix.md).

| Role | Main tasks |
|---|---|
| Requester | Create financial requests, upload attachments, track own requests, view permitted own-request activity |
| Reviewer | View requests across the system, review assigned work, record approval/rejection/return decisions, view permitted activity, analytics, and SLA pages |
| Leadership | View cross-system requests, record permitted decisions, monitor SLA and analytics |
| Admin | Reviewer and leadership capabilities plus controlled user-role assignment |

Unauthenticated users have no protected permissions. Users with no recognized database role must not receive reviewer, leadership, analytics, SLA, or role-assignment access.

## 3. Sign in and account security

1. Open the FinReq application URL supplied by the project administrator.
2. Sign in using the authentication option configured for your environment.
3. Complete the email confirmation or account recovery steps if the environment requires them.
4. If your account has a verified authenticator factor and the session requires MFA, enter the current TOTP code.
5. If you cannot sign in, use the password-recovery flow or contact the administrator.

Never share your password, MFA code, service-role key, or recovery credentials. Do not use another person's test account to perform a review decision.

## 4. Submit a financial request

1. Sign in with a requester account.
2. Open **Submit Request** (`/submit`).
3. Complete the general request information, including title, department, funding source, amount, needed-by date, priority, and description as prompted by the form.
4. Select the funding source and complete the additional fields shown for that source. Research requests may require a grant number and principal investigator; University requests may require a university-program value.
5. Review the routing preview if it is displayed.
6. Add supporting documents when needed.
7. Review the entered values and submit.

The application validates request fields and the database also enforces server-side constraints. If the server rejects a field, review the field-level message and correct the input before retrying.

### Attachment limits

The current client validation configuration allows PDF, PNG, JPG, XLSX, CSV, DOCX, and TXT files. Each file is limited to 10 MB, the request may include up to 10 files, and the combined batch may not exceed 25 MB. Duplicate files in a single batch are deduplicated. Do not upload executables, scripts, or sensitive records that are not required for the request.

### Submission result

The application displays a request identifier and routing/workflow status. Workflow status may be one of the configured modes, including:
- **Started in Power Automate:** an external flow accepted the request.
- **Simulated:** no flow URL was configured; the application recorded simulated initialization. This is not an external notification.
- **Not started / failed:** inspect the message and contact the project administrator if the issue continues.
- **Ambiguous:** external delivery could not be confirmed; do not create a duplicate request merely because a flow response timed out.

## 5. Track your requests

1. Open **My Tracking** (`/tracking`).
2. Review your own submitted requests and their current status.
3. Use the available search/status filters to find a request.
4. Open a request to view its permitted details and activity history.
5. Use refresh/retry controls if the page reports that request status could not be refreshed.

A requester should only see records allowed by the database access policies. If a request is unavailable, confirm that you are signed in with the account that submitted it.

## 6. Review requests and record decisions

These steps apply to authorized reviewer, leadership, or admin users.

1. Sign in with the account that has the required database role.
2. Open **All Requests** (`/requests`).
3. Search, filter, or sort the permitted request list.
4. Select a request to open its detail view.
5. Review the request details, supporting information, activity history, and current approval stage.
6. Use the available decision action to approve, reject, or return the request, as supported by the workflow.
7. Enter a clear, factual decision comment when prompted and submit the decision.
8. Confirm that the request and active approval-stage status have updated.

Only record decisions you are authorized to make. Do not make decisions on behalf of another reviewer. The database and RLS policies are expected to enforce permission boundaries.

## 7. Monitor SLA stages

1. Open **SLA Tracking** (`/sla`) using a reviewer, leadership, or admin account.
2. Review active approval stages, queue names, start/deadline timestamps, and status indicators.
3. Use the dashboard refresh action if data is stale.
4. Investigate approaching or overdue items through the approved review process.

SLA timing depends on the configured approval-stage durations. Confirm institutional timing rules with the project owner; implementation defaults are not a substitute for approved university policy.

## 8. Analytics and CSV export

1. Open **Analytics** (`/analytics`) with a role authorized for analytics.
2. Review the available time window and displayed charts.
3. Use the CSV export control only for an authorized operational need.
4. Save the downloaded file in an approved location and share it only with authorized recipients.

CSV export is a manual download; the current F23 scope does not automatically email or publish reports. Exported data must still be handled as sensitive financial/request information.

**Data-quality caution:** F17 reporting remains open. Some chart inputs may use mock data and the turnaround KPI is currently hardcoded. Do not rely on all dashboard values as authoritative operational financial metrics until F17 is completed and reporting accuracy is verified.

## 9. Troubleshooting

| Symptom | Recommended action |
|---|---|
| Cannot sign in | Check the configured sign-in provider, password, email confirmation, or password reset. |
| MFA code rejected | Confirm device time is synchronized and use the current authenticator code. Contact the administrator if the factor needs recovery. |
| Request form reports validation errors | Review the highlighted fields and funding-source-specific required values. |
| Attachment rejected | Check supported file type, 10 MB per-file limit, 10-file limit, and 25 MB batch limit. |
| Request list unavailable | Refresh once; if access is restricted, verify your assigned role with the administrator. |
| Workflow shows Simulated | The target environment has no `POWER_AUTOMATE_FLOW_URL`; this status does not mean an external flow ran. |
| Workflow shows Ambiguous | Delivery was not confirmed. Check workflow status/activity and contact the administrator before retrying. |
| Analytics values look unexpected | F17 reporting is unfinished; do not use mock/fallback values for financial decisions. |
| CSV export unavailable | Confirm your role, current filters, and that the request data has loaded successfully. |

## 10. Responsible data handling

- Use only the minimum personal and financial data needed for the request.
- Do not use real financial or personal records in development/test environments.
- Do not include credentials, MFA codes, API tokens, or secrets in request descriptions, attachments, issue comments, screenshots, or logs.
- Export only data you are authorized to access.
- Store downloaded reports only in approved locations.
- Report suspected unauthorized access, incorrect role assignment, or audit-history problems to the project administrator.

## 11. Known release-candidate limitations

The following items remain open or require final verification:
- F20 audit-log immutability and audit-data privacy work.
- F17 reporting accuracy and removal of mock-data fallbacks.
- F24 automated reminders and escalation workflows.
- Final live-site end-to-end verification and release sign-off.
- Reproducible CI dependency installation.

Until the team closes the release blockers, this guide should be used for controlled review and testing, not as evidence that the system is approved for production use.

## 12. Related technical documentation

- [Architecture](ARCHITECTURE.md)
- [RBAC role and permission matrix](F21_RBAC_Role_Permission_Matrix.md)
- [Local test environment](F14-TEST-ENVIRONMENT.md)
- [Automated testing and CI](AUTOMATED-TESTING.md)
- [Power Automate workflow](F7_Power_Automate_Workflow.md)
- [Risk and technical debt inventory](DEBT_AND_RISK.md)
