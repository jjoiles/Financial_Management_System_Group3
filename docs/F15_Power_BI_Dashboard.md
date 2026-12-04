# F15: Dashboard Visualization and Power BI Reporting

## Implemented reporting dashboard

The protected `/analytics` route consumes `useFinancialRequests({ automatic: true })`. All KPI cards and charts use the same filtered request population. Empty or failed application reads are not replaced with mock data.

## Source-to-report mapping

| Power BI field | Application source | Meaning |
|---|---|---|
| request_id | `financial_requests.request_number` | Request reference |
| status | `financial_requests.status` | submitted, under_review, approved, rejected, completed |
| amount_usd | `financial_requests.amount` | USD amount |
| funding_source | `financial_requests.funding_source` | department, research, university |
| department | `financial_requests.department` | Reporting category |
| created_at_utc | `financial_requests.created_at` | Submission timestamp |
| updated_at_utc | `financial_requests.updated_at` | Last recorded update |

Report grain: one authorized request per row. Existing Supabase row-level security and request visibility remain authoritative. Reviewer, leadership and admin roles hold `analytics:view`; CSV export is shown only when `analytics:export_csv` is granted.

## Core Power BI measures

```DAX
Submitted Requests = CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] = "submitted")
Pending Requests = CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] IN {"submitted", "under_review"})
Approved Requests = CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] = "approved")
Rejected Requests = CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] = "rejected")
Funding Amount USD = SUM(FinancialRequests[amount_usd])
Average Request USD = AVERAGE(FinancialRequests[amount_usd])
```

## Visuals and filters

The application dashboard includes submitted/approved/rejected trends, funding amount by source, and processing days by department. Filters include week/month/quarter/year grouping, inclusive start/end dates, and department or funding source.

The processing-time chart uses `updated_at - created_at` for terminal requests grouped by department. It is an operational elapsed-time proxy, not an authoritative approval-decision duration. Use the established F19 approval-stage metrics for formal decision turnaround reporting.

## Validation

F15 unit tests cover status counts, empty datasets, funding amount aggregation, date-driven trends, processing durations, and invalid dates. Reconcile counts and funding totals against the same authorized application scope and filter values before external publication.

## Power BI deployment boundary

This repository contains no Power BI tenant/workspace credentials, published PBIX, embedded-report URL, service principal, or gateway configuration. This change supplies the Power BI-ready source contract and measures alongside the working in-app visualization. Publishing or embedding an actual Power BI service report requires authorized tenant/workspace setup. Never commit access tokens or client secrets.
