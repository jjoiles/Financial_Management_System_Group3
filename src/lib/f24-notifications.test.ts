import { describe, expect, it } from "vitest";

import {
  f24NotificationError,
  visibleF24Notifications,
  type F24Notification,
} from "./f24-notifications";

function notification(
  overrides: Partial<F24Notification> = {},
): F24Notification {
  return {
    id: "notification-1",
    event_id: "event-1",
    request_id: "request-1",
    approval_stage_id: "stage-1",
    recipient_user_id: "reviewer-1",
    notification_type: "reminder",
    request_number: "FR-2026-0001",
    queue_id: "department_budget",
    stage_name: "Department Budget",
    title: "Approval deadline approaching",
    message: "This request requires review.",
    deadline_at: "2026-12-04T12:00:00.000Z",
    created_at: "2026-12-03T12:00:00.000Z",
    read_at: null,
    ...overrides,
  };
}

describe("visibleF24Notifications", () => {
  it("returns only notifications belonging to the signed-in recipient", () => {
    const rows = [
      notification({ id: "mine" }),
      notification({ id: "theirs", recipient_user_id: "reviewer-2" }),
    ];

    expect(visibleF24Notifications(rows, "reviewer-1").map((row) => row.id)).toEqual([
      "mine",
    ]);
  });

  it("keeps both reminder and escalation notification types", () => {
    const rows = [
      notification({ id: "reminder", notification_type: "reminder" }),
      notification({ id: "escalation", notification_type: "escalation" }),
    ];

    expect(visibleF24Notifications(rows, "reviewer-1").map((row) => row.id)).toEqual([
      "reminder",
      "escalation",
    ]);
  });

  it("removes duplicate notification IDs and preserves first-seen ordering", () => {
    const rows = [
      notification({ id: "first" }),
      notification({ id: "second" }),
      notification({ id: "first", title: "duplicate" }),
    ];

    expect(visibleF24Notifications(rows, "reviewer-1").map((row) => row.id)).toEqual([
      "first",
      "second",
    ]);
  });

  it("returns an empty list when no rows are supplied", () => {
    expect(visibleF24Notifications([], "reviewer-1")).toEqual([]);
  });
});

describe("f24NotificationError", () => {
  it("uses a restricted-access message for authorization errors", () => {
    expect(f24NotificationError({ code: "42501" })).toMatch(/Access restricted/);
    expect(f24NotificationError({ code: "PGRST301" })).toMatch(/Access restricted/);
  });

  it("explains when the F24 schema is not installed", () => {
    expect(f24NotificationError({ code: "42P01" })).toMatch(/not available/);
    expect(f24NotificationError({ code: "PGRST205" })).toMatch(/not available/);
  });

  it("does not expose database error details to the user", () => {
    expect(f24NotificationError(new Error("private database detail"))).toBe(
      "F24 notifications are temporarily unavailable.",
    );
  });
});
