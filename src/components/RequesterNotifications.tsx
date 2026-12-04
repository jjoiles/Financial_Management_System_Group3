import { useState } from "react";
import { Link } from "@tanstack/react-router";
import { Bell, Check, Loader2, RefreshCw } from "lucide-react";

import { Button } from "@/components/ui/button";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";

import { useRequesterNotifications } from "@/lib/requester-notifications-data";
import { notificationStatusLabel } from "@/lib/requester-notifications";

import { useReviewerNotifications } from "@/lib/reviewer-notifications-data";
import { useF24Notifications } from "@/lib/f24-notifications-data";

import ReviewerNotificationItems from "./ReviewerNotificationItems";
import F24NotificationItems from "./F24NotificationItems";

export default function RequesterNotifications() {
  const [open, setOpen] = useState(false);
  const [marking, setMarking] = useState<string | null>(null);

  const requester = useRequesterNotifications();
  const reviewer = useReviewerNotifications();
  const f24 = useF24Notifications();

  const unread =
    requester.notifications.filter((row) => !row.read_at).length +
    reviewer.notifications.filter((row) => !row.read_at).length +
    f24.notifications.filter((row) => !row.read_at).length;

  const loading = requester.loading || reviewer.loading || f24.loading;

  const refreshAll = () => {
    void requester.reload();
    void reviewer.reload();
    void f24.reload();
  };

  return (
    <Popover
      open={open}
      onOpenChange={(value) => {
        setOpen(value);
        if (value) refreshAll();
      }}
    >
      <PopoverTrigger asChild>
        <Button
          variant="outline"
          size="icon"
          className="relative shrink-0"
          aria-label={`Notifications${unread ? `, ${unread} unread` : ""}`}
          title="Notifications"
        >
          <Bell className="text-muted-foreground" />

          {unread > 0 && (
            <span className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-destructive px-0.5 text-[10px] font-bold text-destructive-foreground">
              {unread}
            </span>
          )}
        </Button>
      </PopoverTrigger>

      <PopoverContent
        align="end"
        className="w-80 max-w-[calc(100vw-2rem)] p-0"
        aria-label="Notifications"
      >
        <div className="flex items-center justify-between border-b border-border px-4 py-3">
          <h2 className="text-sm font-semibold">Notifications</h2>

          <Button
            variant="ghost"
            size="icon"
            title="Refresh notifications"
            aria-label="Refresh notifications"
            disabled={loading}
            onClick={refreshAll}
          >
            <RefreshCw />
          </Button>
        </div>

        <div className="max-h-80 overflow-y-auto">
          {requester.loading && (
            <p role="status" className="flex items-center gap-2 p-4 text-xs text-muted-foreground">
              <Loader2 className="h-4 w-4 animate-spin" />
              Loading notifications…
            </p>
          )}

          {requester.error && (
            <p role="alert" className="p-4 text-xs text-destructive">
              {requester.error}
            </p>
          )}

          {requester.notifications.map((row) => (
            <div
              key={row.id}
              className={`flex items-start gap-2 border-b border-border px-4 py-3 ${
                row.read_at ? "" : "bg-primary/5"
              }`}
            >
              <div className="min-w-0 flex-1">
                <p className="break-words text-xs font-semibold">
                  {row.request_number} · {notificationStatusLabel[row.new_status]}
                </p>

                <p className="mt-1 text-[11px] text-muted-foreground">
                  {new Date(row.created_at).toLocaleString()}
                </p>

                <Button asChild variant="link" size="sm" className="mt-1 h-auto p-0 text-xs">
                  <Link
                    to="/tracking"
                    search={{ request: row.request_id }}
                    onClick={() => setOpen(false)}
                  >
                    View request
                  </Link>
                </Button>
              </div>

              {!row.read_at && (
                <Button
                  variant="ghost"
                  size="icon"
                  title="Mark as read"
                  aria-label={`Mark ${row.request_number} status update as read`}
                  disabled={marking !== null}
                  onClick={async () => {
                    setMarking(`requester:${row.id}`);
                    try {
                      await requester.markRead(row);
                    } finally {
                      setMarking(null);
                    }
                  }}
                >
                  {marking === `requester:${row.id}` ? (
                    <Loader2 className="animate-spin" />
                  ) : (
                    <Check />
                  )}
                </Button>
              )}
            </div>
          ))}

          <ReviewerNotificationItems
            rows={reviewer.notifications}
            loading={reviewer.loading}
            authorized={reviewer.authorized}
            error={reviewer.error}
            setRead={reviewer.setRead}
            close={() => setOpen(false)}
          />

          <F24NotificationItems
            rows={f24.notifications}
            loading={f24.loading}
            error={f24.error}
            setRead={f24.markRead}
            close={() => setOpen(false)}
          />

          {!loading &&
            !requester.error &&
            !reviewer.error &&
            !f24.error &&
            requester.notifications.length === 0 &&
            reviewer.notifications.length === 0 &&
            f24.notifications.length === 0 && (
              <p className="p-4 text-xs text-muted-foreground">No notifications yet.</p>
            )}
        </div>
      </PopoverContent>
    </Popover>
  );
}
