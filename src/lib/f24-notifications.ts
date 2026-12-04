export type F24Notification = {
  id: string;
  event_id: string;
  request_id: string;
  approval_stage_id: string;
  recipient_user_id: string;
  notification_type: "reminder" | "escalation";
  request_number: string;
  queue_id: string;
  stage_name: string;
  title: string;
  message: string;
  deadline_at: string;
  created_at: string;
  read_at: string | null;
};

export const F24_NOTIFICATION_LABELS = {
  reminder: "Approval deadline reminder",
  escalation: "Overdue approval escalation",
} as const;

export function visibleF24Notifications(
  rows: F24Notification[],
  userId: string,
): F24Notification[] {
  const seen = new Set<string>();

  return rows.filter((row) => {
    if (
      row.recipient_user_id !== userId ||
      !["reminder", "escalation"].includes(row.notification_type) ||
      seen.has(row.id)
    ) {
      return false;
    }

    seen.add(row.id);
    return true;
  });
}

export function f24NotificationError(error: unknown): string {
  const code =
    typeof error === "object" && error !== null && "code" in error ? error.code : undefined;

  if (code === "42501" || code === "PGRST301") {
    return "Access restricted. These notifications could not be loaded.";
  }

  if (code === "42P01" || code === "PGRST205") {
    return "F24 notifications are not available in this environment yet.";
  }

  return "F24 notifications are temporarily unavailable.";
}
