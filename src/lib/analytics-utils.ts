export type ReportingWindow = "Week" | "Month" | "Quarter" | "Year";

export type AnalyticsRequest = {
  status: string;
  amount: number;
  submittedAt?: string;
  updatedAt?: string;
  createdAt?: string;
  department?: string;
  fundingType?: string;
};

export type AnalyticsSummary = {
  pending: number;
  submitted: number;
  approved: number;
  rejected: number;
  completed: number;
  avgAmount: number;
  totalRequests: number;
  approvalRate: number;
};

export type ChartDataPoint = {
  month: string;
  submitted: number;
  approved: number;
  rejected: number;
};

export type FundingDistributionPoint = { name: string; value: number };
export type TurnaroundPoint = { department: string; days: number; count: number };

const STATUS = {
  submitted: "Submitted",
  underReview: "Under Review",
  approved: "Approved",
  rejected: "Rejected",
  completed: "Completed",
} as const;

export function calculateAnalyticsSummary(requests: readonly AnalyticsRequest[]): AnalyticsSummary {
  const count = (status: string) => requests.filter((request) => request.status === status).length;
  const terminal = count(STATUS.approved) + count(STATUS.rejected) + count(STATUS.completed);
  return {
    submitted: count(STATUS.submitted),
    pending: count(STATUS.submitted) + count(STATUS.underReview),
    approved: count(STATUS.approved),
    rejected: count(STATUS.rejected),
    completed: count(STATUS.completed),
    avgAmount: requests.length
      ? Math.round(requests.reduce((sum, request) => sum + request.amount, 0) / requests.length)
      : 0,
    totalRequests: requests.length,
    approvalRate: terminal
      ? Math.round(((count(STATUS.approved) + count(STATUS.completed)) / terminal) * 100)
      : 0,
  };
}

function dateOf(request: AnalyticsRequest): Date | null {
  const value = request.createdAt ?? request.submittedAt;
  if (!value) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

function periodStart(date: Date, windowKey: ReportingWindow): Date {
  const start = new Date(date);
  if (windowKey === "Week") {
    const day = (start.getDay() + 6) % 7;
    start.setDate(start.getDate() - day);
  } else if (windowKey === "Month") {
    start.setDate(1);
  } else if (windowKey === "Quarter") {
    start.setMonth(Math.floor(start.getMonth() / 3) * 3, 1);
  } else {
    start.setMonth(0, 1);
  }
  start.setHours(0, 0, 0, 0);
  return start;
}

function keyFor(date: Date, windowKey: ReportingWindow): string {
  if (windowKey === "Week")
    return date.toLocaleDateString("en-US", { month: "short", day: "numeric" });
  if (windowKey === "Month") return date.toLocaleDateString("en-US", { month: "short" });
  if (windowKey === "Quarter") return `Q${Math.floor(date.getMonth() / 3) + 1}`;
  return String(date.getFullYear());
}

/** Derives trend points exclusively from the authorized request rows passed by the caller. */
export function buildRequestTrendData(
  requests: readonly AnalyticsRequest[],
  windowKey: ReportingWindow,
): ChartDataPoint[] {
  const valid = requests
    .map((request) => ({ request, date: dateOf(request) }))
    .filter((entry): entry is { request: AnalyticsRequest; date: Date } => !!entry.date);
  if (!valid.length) return [];
  const latest = valid.reduce(
    (max, entry) => (entry.date > max ? entry.date : max),
    valid[0]!.date,
  );
  const current = periodStart(latest, windowKey);
  const periods: Date[] = [];
  const count = windowKey === "Week" || windowKey === "Quarter" ? 8 : windowKey === "Month" ? 6 : 4;
  for (let i = count - 1; i >= 0; i--) {
    const date = new Date(current);
    if (windowKey === "Week") date.setDate(date.getDate() - i * 7);
    else if (windowKey === "Month") date.setMonth(date.getMonth() - i);
    else if (windowKey === "Quarter") date.setMonth(date.getMonth() - i * 3);
    else date.setFullYear(date.getFullYear() - i);
    periods.push(date);
  }
  return periods.map((period) => {
    const end = new Date(period);
    if (windowKey === "Week") end.setDate(end.getDate() + 7);
    else if (windowKey === "Month") end.setMonth(end.getMonth() + 1);
    else if (windowKey === "Quarter") end.setMonth(end.getMonth() + 3);
    else end.setFullYear(end.getFullYear() + 1);
    const inPeriod = valid
      .filter(({ date }) => date >= period && date < end)
      .map(({ request }) => request);
    return {
      month: keyFor(period, windowKey),
      submitted: inPeriod.length,
      approved: inPeriod.filter(
        (request) => request.status === STATUS.approved || request.status === STATUS.completed,
      ).length,
      rejected: inPeriod.filter((request) => request.status === STATUS.rejected).length,
    };
  });
}

export function buildFundingDistribution(
  requests: readonly AnalyticsRequest[],
): FundingDistributionPoint[] {
  const totals = new Map<string, number>();
  for (const request of requests) {
    const category = request.fundingType?.trim() || "Unspecified";
    totals.set(category, (totals.get(category) ?? 0) + request.amount);
  }
  return [...totals].map(([name, value]) => ({ name, value }));
}

export function buildTurnaroundByDepartment(
  requests: readonly AnalyticsRequest[],
): TurnaroundPoint[] {
  const groups = new Map<string, number[]>();
  for (const request of requests) {
    if (
      request.status !== STATUS.approved &&
      request.status !== STATUS.rejected &&
      request.status !== STATUS.completed
    )
      continue;
    const start = dateOf(request);
    if (!start || !request.updatedAt) continue;
    const end = new Date(request.updatedAt);
    if (Number.isNaN(end.getTime()) || end < start) continue;
    const key = request.department?.trim() || "Unspecified";
    const durations = groups.get(key) ?? [];
    durations.push((end.getTime() - start.getTime()) / 86_400_000);
    groups.set(key, durations);
  }
  return [...groups]
    .map(([department, durations]) => ({
      department,
      days: Number(
        (durations.reduce((sum, value) => sum + value, 0) / durations.length).toFixed(1),
      ),
      count: durations.length,
    }))
    .sort((a, b) => b.days - a.days);
}
