import type { RequestStatus, FundingType, FinancialRequest } from "@/lib/mock-data";

import { readRoutingDecision, type RoutingDecision } from "@/lib/routing/engine";

import { readRequestMetadata, type RequestMetadata } from "@/lib/request-utils";

// Pure mapping from a financial_requests database row to the UI shape.
// Kept free of React, Supabase, and auth imports so it can be unit tested.

export type DbRow = {
  id: string;
  request_number: string;
  user_id: string;
  title: string;
  requester_email: string;
  department: string;
  funding_source: "department" | "research" | "university";
  amount: number | string;
  needed_by: string;
  priority: "low" | "medium" | "high";
  description: string;
  status: "submitted" | "under_review" | "approved" | "rejected" | "completed";
  created_at: string;
  updated_at: string;
  routed_to: string | null;
  metadata?: Record<string, unknown>;
  request_attachments?: { count: number }[];
};

export type ActiveApprovalStage = {
  id: string;
  stageOrder: number;
  queueId: string;
  stageName: string;
  startedAt: string;
  deadlineAt: string;
  durationHours: number;
};

const fundingMap: Record<DbRow["funding_source"], FundingType> = {
  department: "Department",
  research: "R",
  university: "U",
};

const statusMap: Record<DbRow["status"], RequestStatus> = {
  submitted: "Submitted",
  under_review: "Under Review",
  approved: "Approved",
  rejected: "Rejected",
  completed: "Completed",
};

const priorityMap = {
  low: "Low",
  medium: "Medium",
  high: "High",
} as const;

export type EnrichedRequest = FinancialRequest & {
  uuid: string;
  email: string;
  neededBy: string;
  routedTo: string | null;
  routing: RoutingDecision | null;
  metadata?: RequestMetadata | null;
  userId: string | null;
  createdAt: string;
  activeStage: ActiveApprovalStage | null;
};

export const toEnriched = (
  row: DbRow,
  fallbackName?: string,
  activeStage: ActiveApprovalStage | null = null,
): EnrichedRequest => ({
  uuid: row.id,
  id: row.request_number,
  title: row.title,
  requester: fallbackName ?? row.requester_email,
  email: row.requester_email,
  department: row.department,
  fundingType: fundingMap[row.funding_source],
  amount: Number(row.amount),
  status: statusMap[row.status],
  submittedAt: (row.created_at ?? "").slice(0, 10),
  createdAt: row.created_at ?? "",
  updatedAt: (row.updated_at ?? row.created_at ?? "").slice(0, 10),
  description: row.description,
  attachments:
    row.request_attachments?.[0]?.count ??
    Number((row.metadata as { attachmentCount?: number } | undefined)?.attachmentCount ?? 0),
  priority: priorityMap[row.priority],
  neededBy: row.needed_by,
  routedTo: row.routed_to,
  routing: readRoutingDecision(row.metadata),
  metadata: readRequestMetadata(row.metadata),
  userId: row.user_id ?? null,
  activeStage,
});
