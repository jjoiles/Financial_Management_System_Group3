# F15: Dashboard Visualization and Power BI Reporting

## Implemented reporting dashboard

The protected `/analytics` route consumes `useFinancialRequests({ automatic: true })`. All KPI cards and charts use the same filtered request population. It does not replace an empty or failed application read with mock data.

## Source-to-report mapping

| Power BI field | Application source | Meaning |
|---|---|---|
| request_id | `financial_requests.request_number` | Request reference |
| status | `financial_requests.status` | Submitted, Under Review, Approved, Rejected, Completed |
| amount_usd | `financial_requests.amount` | USD amount |
| funding_source | `financial_requests.funding_source` | department, research, university |
| department | `financial_requests.department` | Reporting category |
| created_at_utc | `financial_requests.created_at` | Submission timestamp |
| updated_at_utc | `financial_requests.updated_at` | Last recorded update |

The report grain is one authorized financial request per row. The existing Supabase row-level security and request visibility behavior remain authoritative. Reviewer, leadership and admin roles hold the existing `analytics:view` permission. CSV export is shown only for roles with `analytics:export_csv`.

## Core Power BI measures

```DAX
Submitted Requests =
    CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] = "submitted")

Pending Requests =
    CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] IN {"submitted", "under_review"})

Approved Requests =
    CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] = "approved")

Rejected Requests =
    CALCULATE(COUNTROWS(FinancialRequests), FinancialRequests[status] = "rejected")

Funding Amount USD = SUM(FinancialRequests[amount_usd])
Average Request USD = AVERAGE(FinancialRequests[amount_usd])
```

## Visuals and filters

The application dashboard includes submitted/approved/rejected trends, funding amount by source, and processing days by department. Filters include reporting grain (week, month, quarter, year), inclusive start/end date, and department or funding source.

The processing-time chart currently uses `updated_at - created_at` for terminal requests, grouped by department. This is an operational elapsed-time proxy, not the authoritative decision-stage metric. Use the established F19 approval-stage decision metrics when formal approval turnaround is required.

## Validation

F15 analytics unit tests cover status counts, empty authorized datasets, source amount aggregation, date-driven trend grouping, processing durations and invalid dates. For deployment validation, reconcile counts and funding totals against the same authorized application scope, date range and category.

## Power BI external deployment boundary

No Power BI tenant/workspace credentials, published PBIX, embedded-report URL, service principal or gateway configuration exists in this repository. Therefore, this change supplies the Power BI-ready source contract and measures, alongside the working in-app visualization. Publishing or embedding an actual Power BI service report requires authorized tenant/workspace setup. Never commit access tokens or client secrets.
