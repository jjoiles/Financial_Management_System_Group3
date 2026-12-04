import { useState } from "react";
import { Link } from "@tanstack/react-router";
import { Check, Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { F24_NOTIFICATION_LABELS, type F24Notification } from "@/lib/f24-notifications";

export default function F24NotificationItems({
  rows,
  loading,
  error,
  setRead,
  close,
}: {
  rows: F24Notification[];
  loading: boolean;
  error: string | null;
  setRead: (row: F24Notification) => Promise<void>;
  close: () => void;
}) {
  const [marking, setMarking] = useState<string | null>(null);

  if (!loading && !error && rows.length === 0) return null;

  return (
    <section aria-label="Deadline reminders and escalations" className="border-t border-border">
      <h3 className="px-4 pt-3 text-xs font-semibold">Deadline reminders & escalations</h3>

      {loading && (
        <p role="status" className="p-4 text-xs text-muted-foreground">
          Loading deadline notifications…
        </p>
      )}

      {error && (
        <p role="alert" className="p-4 text-xs text-destructive">
          {error}
        </p>
      )}

      {!error &&
        !loading &&
        rows.map((row) => (
          <div
            key={row.id}
            className={`flex items-start gap-2 border-b border-border px-4 py-3 ${
              row.read_at ? "" : "bg-primary/5"
            }`}
          >
            <div className="min-w-0 flex-1">
              <p className="break-words text-xs font-semibold">
                {row.request_number} · {F24_NOTIFICATION_LABELS[row.notification_type]}
              </p>

              <p className="mt-1 text-xs text-foreground">{row.title}</p>

              <p className="mt-1 text-[11px] text-muted-foreground">
                {row.stage_name} · {row.queue_id}
              </p>

              <p className="mt-1 text-[11px] text-muted-foreground">
                Deadline: {new Date(row.deadline_at).toLocaleString()}
              </p>

              <p className="mt-1 text-[11px] text-muted-foreground">
                {new Date(row.created_at).toLocaleString()}
              </p>

              <Button asChild variant="link" size="sm" className="mt-1 h-auto p-0 text-xs">
                <Link to="/requests" search={{ request: row.request_id }} onClick={close}>
                  View request
                </Link>
              </Button>
            </div>

            {!row.read_at && (
              <Button
                variant="ghost"
                size="icon"
                title="Mark as read"
                aria-label={`Mark ${row.request_number} F24 alert as read`}
                disabled={marking !== null}
                onClick={async () => {
                  setMarking(row.id);
                  try {
                    await setRead(row);
                  } finally {
                    setMarking(null);
                  }
                }}
              >
                {marking === row.id ? <Loader2 className="animate-spin" /> : <Check />}
              </Button>
            )}
          </div>
        ))}
    </section>
  );
}
