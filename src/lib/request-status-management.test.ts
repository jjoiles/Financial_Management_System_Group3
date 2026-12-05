import { describe, expect, it } from "vitest";
import {
  canManageRequestStatus,
  getDirectStatusActions,
  getExpectedDatabaseStatus,
  getNextDatabaseStatus,
  requestStatusErrorMessage,
} from "@/lib/request-status-management";

describe("administrator request status management", () => {
  it("requires Submitted to enter Under Review before approval", () => {
    expect(getDirectStatusActions("Submitted", false)).toEqual(["start_review"]);
    expect(getNextDatabaseStatus("Submitted", "start_review")).toBe("under_review");
    expect(getNextDatabaseStatus("Submitted", "approve")).toBeNull();
  });

  it("allows Under Review to become Approved", () => {
    expect(getNextDatabaseStatus("Under Review", "approve")).toBe("approved");
  });

  it("allows Under Review to become Rejected", () => {
    expect(getNextDatabaseStatus("Under Review", "reject")).toBe("rejected");
  });

  it("allows Approved or Rejected requests to become Completed, never to reopen", () => {
    expect(getNextDatabaseStatus("Approved", "complete")).toBe("completed");
    expect(getNextDatabaseStatus("Rejected", "complete")).toBe("completed");
    expect(getDirectStatusActions("Completed", false)).toEqual([]);
    expect(getNextDatabaseStatus("Approved", "start_review")).toBeNull();
  });

  it("uses direct decisions only when the optional stage-backed path is absent", () => {
    expect(getDirectStatusActions("Under Review", true)).toEqual([]);
    expect(getDirectStatusActions("Under Review", false)).toEqual(["approve", "reject"]);
  });

  it("lets an administrator manage another user's request", () => {
    expect(canManageRequestStatus(["admin"], "admin-1", "requester-1")).toBe(true);
  });

  it("allows an administrator to review their own request", () => {
    expect(canManageRequestStatus(["admin"], "admin-1", "admin-1")).toBe(true);
  });

  it("does not give regular requesters administrative status controls", () => {
    expect(canManageRequestStatus(["requester"], "requester-1", "requester-2")).toBe(false);
  });

  it("keeps administrator requester access separate from review permission", () => {
    expect(canManageRequestStatus(["admin", "requester"], "admin-1", "requester-1")).toBe(true);
    expect(canManageRequestStatus(["admin", "requester"], "admin-1", "admin-1")).toBe(true);
  });

  it("does not allow requester self-review", () => {
    expect(canManageRequestStatus(["requester"], "owner", "owner")).toBe(false);
  });

  it("does not extend self-review to leadership-only accounts", () => {
    expect(canManageRequestStatus(["leadership"], "owner", "owner")).toBe(false);
  });

  it("uses the persisted enum values for concurrency-checked updates", () => {
    expect(getExpectedDatabaseStatus("Submitted")).toBe("submitted");
    expect(getExpectedDatabaseStatus("Under Review")).toBe("under_review");
  });

  it("provides safe actionable errors for self-review, MFA and permission denials", () => {
    expect(requestStatusErrorMessage({ message: "Cannot review your own request" })).toContain(
      "Another administrator",
    );
    expect(requestStatusErrorMessage({ message: "AAL2 required" })).toContain("authenticator");
    expect(requestStatusErrorMessage({ code: "42501" })).toContain("permission");
  });
});
