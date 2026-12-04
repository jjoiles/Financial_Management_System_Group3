import { describe, expect, it } from "vitest";
import {
  buildFundingDistribution,
  buildRequestTrendData,
  buildTurnaroundByDepartment,
  calculateAnalyticsSummary,
} from "./analytics-utils";

const requests = [
  {
    status: "Submitted",
    amount: 100,
    submittedAt: "2026-11-01",
    createdAt: "2026-11-01T10:00:00Z",
    updatedAt: "2026-11-01",
    department: "Biology",
    fundingType: "Research",
  },
  {
    status: "Under Review",
    amount: 200,
    submittedAt: "2026-11-02",
    createdAt: "2026-11-02T10:00:00Z",
    updatedAt: "2026-11-03",
    department: "Biology",
    fundingType: "Research",
  },
  {
    status: "Approved",
    amount: 300,
    submittedAt: "2026-11-03",
    createdAt: "2026-11-03T10:00:00Z",
    updatedAt: "2026-11-05",
    department: "Chemistry",
    fundingType: "Department",
  },
  {
    status: "Rejected",
    amount: 400,
    submittedAt: "2026-11-04",
    createdAt: "2026-11-04T10:00:00Z",
    updatedAt: "2026-11-06",
    department: "Chemistry",
    fundingType: "Department",
  },
  {
    status: "Completed",
    amount: 500,
    submittedAt: "2026-11-05",
    createdAt: "2026-11-05T10:00:00Z",
    updatedAt: "2026-11-07",
    department: "Chemistry",
    fundingType: "University",
  },
];

describe("F15 dashboard analytics", () => {
  it("counts submitted, pending, approved, rejected and completed independently", () => {
    expect(calculateAnalyticsSummary(requests)).toEqual({
      submitted: 1,
      pending: 2,
      approved: 1,
      rejected: 1,
      completed: 1,
      avgAmount: 300,
      totalRequests: 5,
      approvalRate: 67,
    });
  });

  it("returns zero-safe metrics for an empty authorized dataset", () => {
    expect(calculateAnalyticsSummary([])).toEqual({
      submitted: 0,
      pending: 0,
      approved: 0,
      rejected: 0,
      completed: 0,
      avgAmount: 0,
      totalRequests: 0,
      approvalRate: 0,
    });
    expect(buildFundingDistribution([])).toEqual([]);
    expect(buildRequestTrendData([], "Month")).toEqual([]);
  });

  it("aggregates funding activity by source using amount totals", () => {
    expect(buildFundingDistribution(requests)).toEqual([
      { name: "Research", value: 300 },
      { name: "Department", value: 700 },
      { name: "University", value: 500 },
    ]);
  });

  it("builds date-driven trends from application records", () => {
    expect(buildRequestTrendData(requests, "Month").at(-1)).toEqual({
      month: "Nov",
      submitted: 5,
      approved: 2,
      rejected: 1,
    });
  });

  it("calculates processing-day averages only for terminal requests with valid dates", () => {
    expect(buildTurnaroundByDepartment(requests)).toEqual([
      { department: "Chemistry", days: 1.6, count: 3 },
    ]);
  });

  it("excludes invalid, negative and pending processing durations", () => {
    expect(
      buildTurnaroundByDepartment([
        {
          status: "Approved",
          amount: 10,
          createdAt: "2026-11-04T00:00:00Z",
          updatedAt: "2026-11-03",
          department: "Bad date",
        },
        {
          status: "Submitted",
          amount: 10,
          createdAt: "2026-11-01T00:00:00Z",
          updatedAt: "2026-11-03",
          department: "Pending",
        },
      ]),
    ).toEqual([]);
  });
});
