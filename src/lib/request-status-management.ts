import type { RequestStatus, UserRole } from "@/lib/mock-data";
import type { DbRow } from "@/lib/request-mapper";

export type RequestStatusAction = "start_review" | "approve" | "reject" | "complete";

const databaseStatus: Record<RequestStatus, DbRow["status"]> = {
  Submitted: "submitted",
  "Under Review": "under_review",
  Approved: "approved",
  Rejected: "rejected",
  Completed: "completed",
};

const actionStatus: Record<RequestStatusAction, DbRow["status"]> = {
  start_review: "under_review",
  approve: "approved",
  reject: "rejected",
  complete: "completed",
};

/** Administrator self-review is allowed; other existing reviewers require another owner. */
export function canManageRequestStatus(
  roles: readonly UserRole[],
  userId: string | null | undefined,
  ownerId: string | null | undefined,
): boolean {
  return Boolean(
    userId &&
    ownerId &&
    (roles.includes("admin") || (roles.includes("leadership") && userId !== ownerId)),
  );
}

/**
 * Direct status actions available without replacing the optional stage-backed
 * decision path. Submitted requests must enter review before a final decision.
 */
export function getDirectStatusActions(
  status: RequestStatus,
  hasActiveStage: boolean,
): RequestStatusAction[] {
  if (status === "Submitted") return ["start_review"];
  if (status === "Under Review") return hasActiveStage ? [] : ["approve", "reject"];
  if (status === "Approved" || status === "Rejected") return ["complete"];
  return [];
}

export function getNextDatabaseStatus(
  currentStatus: RequestStatus,
  action: RequestStatusAction,
): DbRow["status"] | null {
  const allowed = getDirectStatusActions(currentStatus, false);
  return allowed.includes(action) ? actionStatus[action] : null;
}

export function getExpectedDatabaseStatus(status: RequestStatus): DbRow["status"] {
  return databaseStatus[status];
}

export function requestStatusErrorMessage(error: { code?: string; message?: string }): string {
  const message = error.message ?? "";
  if (/own request/i.test(message)) {
    return "You cannot change the status of your own request. Another administrator must review it.";
  }
  if (/aal2|authenticator/i.test(message)) {
    return "Verify your authenticator app before changing request statuses.";
  }
  if (/approval workflow/i.test(message)) {
    return "This status change is not allowed by the approval workflow. Refresh and try again.";
  }
  if (error.code === "42501" || /permission|restricted|authorized/i.test(message)) {
    return "You do not have permission to change this request's status.";
  }
  return "The status could not be saved. Refresh the request and try again.";
}
