import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import type {
  ChartDataPoint,
  FundingDistributionPoint,
  ReportingWindow,
  TurnaroundPoint,
} from "@/lib/analytics-utils";

interface AnalyticsVisualizationsProps {
  windowKey: ReportingWindow;
  timeWindowData: ChartDataPoint[];
  fundingDistribution: FundingDistributionPoint[];
  turnaroundData: TurnaroundPoint[];
}

const CHART_COLORS = [
  "var(--color-chart-1)",
  "var(--color-chart-2)",
  "var(--color-chart-3)",
  "var(--color-chart-4)",
  "var(--color-chart-5)",
];
const tooltipContentStyle = {
  backgroundColor: "var(--color-card)",
  border: "1px solid var(--color-border)",
  borderRadius: "8px",
  fontSize: "12px",
};

export default function AnalyticsVisualizations({
  windowKey,
  timeWindowData,
  fundingDistribution,
  turnaroundData,
}: AnalyticsVisualizationsProps) {
  return (
    <>
      <div className="grid gap-4 xl:grid-cols-2">
        <section
          className="rounded-2xl border border-border bg-card p-5 shadow-sm"
          aria-label="Request trend visualization"
        >
          <h3 className="mb-4 text-sm font-semibold text-card-foreground">
            {windowKey} Request Trends
          </h3>
          {timeWindowData.length ? (
            <ResponsiveContainer width="100%" height={260}>
              <BarChart data={timeWindowData}>
                <CartesianGrid strokeDasharray="3 3" stroke="var(--color-border)" />
                <XAxis
                  dataKey="month"
                  tick={{ fontSize: 11 }}
                  stroke="var(--color-muted-foreground)"
                />
                <YAxis
                  allowDecimals={false}
                  tick={{ fontSize: 11 }}
                  stroke="var(--color-muted-foreground)"
                />
                <Tooltip contentStyle={tooltipContentStyle} />
                <Legend />
                <Bar
                  dataKey="submitted"
                  fill={CHART_COLORS[0]}
                  name="Submitted"
                  radius={[4, 4, 0, 0]}
                />
                <Bar
                  dataKey="approved"
                  fill={CHART_COLORS[1]}
                  name="Approved"
                  radius={[4, 4, 0, 0]}
                />
                <Bar
                  dataKey="rejected"
                  fill={CHART_COLORS[4]}
                  name="Rejected"
                  radius={[4, 4, 0, 0]}
                />
              </BarChart>
            </ResponsiveContainer>
          ) : (
            <p className="py-16 text-center text-sm text-muted-foreground">
              No request records in this reporting period.
            </p>
          )}
        </section>

        <section
          className="rounded-2xl border border-border bg-card p-5 shadow-sm"
          aria-label="Funding activity visualization"
        >
          <h3 className="mb-4 text-sm font-semibold text-card-foreground">
            Funding Activity by Source (USD)
          </h3>
          {fundingDistribution.length ? (
            <ResponsiveContainer width="100%" height={260}>
              <PieChart>
                <Pie
                  data={fundingDistribution}
                  cx="50%"
                  cy="50%"
                  innerRadius={60}
                  outerRadius={90}
                  paddingAngle={3}
                  dataKey="value"
                  nameKey="name"
                >
                  {fundingDistribution.map((entry, index) => (
                    <Cell key={entry.name} fill={CHART_COLORS[index % CHART_COLORS.length]} />
                  ))}
                </Pie>
                <Tooltip
                  contentStyle={tooltipContentStyle}
                  formatter={(value) => [
                    `$${Number(value).toLocaleString("en-US", { maximumFractionDigits: 2 })}`,
                    "Amount",
                  ]}
                />
                <Legend
                  formatter={(value: string) => <span style={{ fontSize: "11px" }}>{value}</span>}
                />
              </PieChart>
            </ResponsiveContainer>
          ) : (
            <p className="py-16 text-center text-sm text-muted-foreground">
              No funding records available.
            </p>
          )}
        </section>
      </div>

      <section
        className="rounded-2xl border border-border bg-card p-5 shadow-sm"
        aria-label="Processing turnaround visualization"
      >
        <h3 className="mb-2 text-sm font-semibold text-card-foreground">
          Average Processing Time by Department
        </h3>
        <p className="mb-4 text-xs text-muted-foreground">
          Days from submission to last recorded update for approved, rejected, or completed
          requests.
        </p>
        {turnaroundData.length ? (
          <ResponsiveContainer width="100%" height={Math.max(220, turnaroundData.length * 42)}>
            <BarChart data={turnaroundData} layout="vertical" margin={{ left: 8, right: 20 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="var(--color-border)" />
              <XAxis type="number" tick={{ fontSize: 11 }} stroke="var(--color-muted-foreground)" />
              <YAxis
                dataKey="department"
                type="category"
                tick={{ fontSize: 11 }}
                width={110}
                stroke="var(--color-muted-foreground)"
              />
              <Tooltip
                contentStyle={tooltipContentStyle}
                formatter={(value) => [`${Number(value).toFixed(1)} days`, "Average"]}
              />
              <Bar dataKey="days" fill={CHART_COLORS[0]} radius={[0, 4, 4, 0]} name="Days" />
            </BarChart>
          </ResponsiveContainer>
        ) : (
          <p className="py-10 text-center text-sm text-muted-foreground">
            No completed requests with valid processing dates.
          </p>
        )}
      </section>
    </>
  );
}
