import { createFileRoute } from "@tanstack/react-router";
import { useMemo, useState } from "react";
import { Download, Filter, FolderKanban, Gauge, TrendingUp } from "lucide-react";

import AnalyticsSummaryCards from "@/components/analytics/AnalyticsSummaryCards";
import AnalyticsVisualizations from "@/components/analytics/AnalyticsVisualizations";
import { useFinancialRequests } from "@/lib/requests-data";
import { buildFinancialReportCsv } from "@/lib/csv-export";
import {
  buildFundingDistribution,
  buildRequestTrendData,
  buildTurnaroundByDepartment,
  calculateAnalyticsSummary,
  type ReportingWindow,
} from "@/lib/analytics-utils";
import { formatCurrency } from "@/lib/format";
import { useAppContext } from "@/lib/app-context";
import {
  buildUnauthorizedAccessResponse,
  canAccessRoute,
  getAuthorizedActionState,
} from "@/lib/rbac";

export const Route = createFileRoute("/analytics")({
  component: AnalyticsPage,
  head: () => ({
    meta: [
      { title: "Analytics — FinReq" },
      { name: "description", content: "Financial request analytics and insights dashboard." },
      { property: "og:title", content: "Analytics — FinReq" },
      {
        property: "og:description",
        content: "Financial request analytics and insights dashboard.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary" },
    ],
  }),
});

function AnalyticsPage() {
  const { role } = useAppContext();
  const isRouteAllowed = canAccessRoute([role], "/analytics");
  const actionState = getAuthorizedActionState([role]);
  const { data: requests, loading, error, reload } = useFinancialRequests({ automatic: true });
  const [windowKey, setWindowKey] = useState<ReportingWindow>("Month");
  const [category, setCategory] = useState("All");
  const [startDate, setStartDate] = useState("");
  const [endDate, setEndDate] = useState("");

  const departments = useMemo(
    () => [...new Set(requests.map((request) => request.department).filter(Boolean))].sort(),
    [requests],
  );
  const filteredRequests = useMemo(
    () =>
      requests.filter((request) => {
        const submitted = request.createdAt || request.submittedAt;
        if (startDate && submitted < startDate) return false;
        if (endDate && submitted > `${endDate}T23:59:59`) return false;
        if (
          category !== "All" &&
          request.department !== category &&
          request.fundingType !== category
        )
          return false;
        return true;
      }),
    [requests, startDate, endDate, category],
  );

  const summary = useMemo(() => calculateAnalyticsSummary(filteredRequests), [filteredRequests]);
  const trendData = useMemo(
    () => buildRequestTrendData(filteredRequests, windowKey),
    [filteredRequests, windowKey],
  );
  const fundingData = useMemo(() => buildFundingDistribution(filteredRequests), [filteredRequests]);
  const turnaroundData = useMemo(
    () => buildTurnaroundByDepartment(filteredRequests),
    [filteredRequests],
  );

  if (!isRouteAllowed) {
    const unauthorized = buildUnauthorizedAccessResponse({
      isAuthenticated: true,
      userRoles: [role],
      targetPath: "/analytics",
    });
    return (
      <div className="rounded-xl border border-destructive/30 bg-destructive/5 p-6">
        <h1 className="text-lg font-semibold text-foreground">{unauthorized.title}</h1>
        <p className="mt-1 text-sm text-muted-foreground">{unauthorized.message}</p>
      </div>
    );
  }

  const kpis = [
    { label: "Submitted", value: String(summary.submitted) },
    { label: "Approved", value: String(summary.approved) },
    { label: "Rejected", value: String(summary.rejected) },
    { label: "Pending", value: String(summary.pending) },
  ];

  const templates = [
    {
      title: "Operational Snapshot",
      description: `${summary.totalRequests} requests in the selected reporting scope`,
      icon: Gauge,
      trend: `${summary.completed} completed requests`,
    },
    {
      title: "Funding Mix",
      description: `${summary.approvalRate}% approval rate among terminal decisions`,
      icon: FolderKanban,
      trend: `${formatCurrency(summary.avgAmount)} average request amount`,
    },
    {
      title: "Processing Overview",
      description: `${turnaroundData.reduce((sum, item) => sum + item.count, 0)} requests with valid processing dates`,
      icon: TrendingUp,
      trend: error ? "Data read needs attention" : "Calculated from application records",
    },
  ];

  const exportReport = () => {
    if (!actionState.canExportAnalyticsCsv) return;
    const csv = buildFinancialReportCsv(filteredRequests);
    const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = `financial-report-${windowKey.toLowerCase()}.csv`;
    link.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
        <div>
          <h1 className="text-2xl font-bold font-[family-name:var(--font-display)] text-foreground">
            Financial Analytics Dashboard
          </h1>
          <p className="mt-1 text-sm text-muted-foreground">
            Request status, funding activity, and processing performance
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-3">
          <div className="flex items-center gap-2 rounded-xl border border-border bg-card px-2 py-1.5 text-sm text-muted-foreground">
            <Filter className="h-4 w-4" />
            <select
              aria-label="Select reporting window"
              value={windowKey}
              onChange={(event) => setWindowKey(event.target.value as ReportingWindow)}
              className="bg-transparent pr-1 text-sm text-foreground outline-none"
            >
              <option value="Week">Week</option>
              <option value="Month">Month</option>
              <option value="Quarter">Quarter</option>
              <option value="Year">Year</option>
            </select>
          </div>
          <select
            aria-label="Filter by department or funding category"
            value={category}
            onChange={(event) => setCategory(event.target.value)}
            className="rounded-xl border border-border bg-card px-3 py-2 text-sm text-foreground"
          >
            <option value="All">All departments and funding</option>
            {departments.map((department) => (
              <option key={department} value={department}>
                {department}
              </option>
            ))}
            {[...new Set(requests.map((request) => request.fundingType).filter(Boolean))]
              .sort()
              .map((funding) => (
                <option key={funding} value={funding}>
                  {funding} funding
                </option>
              ))}
          </select>
          <label className="flex items-center gap-2 text-xs text-muted-foreground">
            From
            <input
              aria-label="Start date"
              type="date"
              value={startDate}
              max={endDate || undefined}
              onChange={(event) => setStartDate(event.target.value)}
              className="rounded-lg border border-border bg-card px-2 py-2 text-foreground"
            />
          </label>
          <label className="flex items-center gap-2 text-xs text-muted-foreground">
            To
            <input
              aria-label="End date"
              type="date"
              value={endDate}
              min={startDate || undefined}
              onChange={(event) => setEndDate(event.target.value)}
              className="rounded-lg border border-border bg-card px-2 py-2 text-foreground"
            />
          </label>
          <button
            type="button"
            onClick={() => void reload()}
            disabled={loading}
            className="rounded-xl border border-border bg-card px-3 py-2 text-sm font-medium text-foreground disabled:opacity-50"
          >
            Refresh
          </button>
          {actionState.canExportAnalyticsCsv && (
            <button
              type="button"
              onClick={exportReport}
              className="inline-flex items-center gap-2 rounded-xl border border-border bg-card px-3 py-2 text-sm font-medium text-foreground transition hover:bg-accent"
            >
              <Download className="h-4 w-4" /> Export CSV
            </button>
          )}
        </div>
      </div>

      {error && (
        <div
          role="alert"
          className="rounded-xl border border-destructive/30 bg-destructive/5 p-4 text-sm text-foreground"
        >
          Analytics data could not be fully refreshed: {error}. Displayed values are limited to
          records returned by your authorized session.
        </div>
      )}
      {loading && (
        <p className="text-sm text-muted-foreground" role="status">
          Loading authorized financial request data…
        </p>
      )}
      {!loading && !error && requests.length === 0 && (
        <div className="rounded-xl border border-border bg-card p-5 text-sm text-muted-foreground">
          No financial request records are available to this account. No sample data is substituted
          in this dashboard.
        </div>
      )}

      <AnalyticsSummaryCards items={kpis} />

      <div className="grid gap-4 xl:grid-cols-3">
        {templates.map(({ title, description, icon: Icon, trend }) => (
          <div key={title} className="rounded-2xl border border-border bg-card p-5 shadow-sm">
            <div className="flex items-center justify-between">
              <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-primary/10 text-primary">
                <Icon className="h-5 w-5" />
              </div>
            </div>
            <h3 className="mt-4 text-base font-semibold text-card-foreground">{title}</h3>
            <p className="mt-2 text-sm text-muted-foreground">{description}</p>
            <p className="mt-4 text-xs font-medium uppercase tracking-wide text-primary">{trend}</p>
          </div>
        ))}
      </div>

      <AnalyticsVisualizations
        windowKey={windowKey}
        timeWindowData={trendData}
        fundingDistribution={fundingData}
        turnaroundData={turnaroundData}
      />
    </div>
  );
}
