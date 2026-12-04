import { useCallback, useEffect, useRef, useState } from "react";
import { f24NotificationClient } from "./f24-notification-client";
import {
  f24NotificationError,
  visibleF24Notifications,
  type F24Notification,
} from "./f24-notifications";
import { useAuth } from "@/lib/auth-context";

export function useF24Notifications() {
  const { user, needsMfa } = useAuth();
  const userId = user?.id;

  const generation = useRef(0);
  const inFlight = useRef(false);

  const [state, setState] = useState<{
    owner?: string;
    rows: F24Notification[];
    loading: boolean;
    error: string | null;
  }>({
    rows: [],
    loading: false,
    error: null,
  });

  const reload = useCallback(async () => {
    if (!userId || needsMfa || inFlight.current) return;

    const version = generation.current;
    inFlight.current = true;

    try {
      const { data, error } = await f24NotificationClient
        .from("f24_notifications")
        .select(
          "id, event_id, request_id, approval_stage_id, recipient_user_id, notification_type, request_number, queue_id, stage_name, title, message, deadline_at, created_at, read_at",
        )
        .eq("recipient_user_id", userId)
        .order("created_at", { ascending: false })
        .order("id", { ascending: false })
        .limit(100);

      if (error) throw error;

      if (version === generation.current) {
        setState({
          owner: userId,
          rows: visibleF24Notifications(data ?? [], userId),
          loading: false,
          error: null,
        });
      }
    } catch (error) {
      if (version === generation.current) {
        setState({
          owner: userId,
          rows: [],
          loading: false,
          error: f24NotificationError(error),
        });
      }
    } finally {
      if (version === generation.current) {
        inFlight.current = false;
      }
    }
  }, [userId, needsMfa]);

  useEffect(() => {
    generation.current += 1;
    inFlight.current = false;

    setState({
      owner: userId,
      rows: [],
      loading: !!userId && !needsMfa,
      error: null,
    });

    if (!userId || needsMfa) return;

    void reload();

    const refresh = () => {
      if (document.visibilityState === "visible") {
        void reload();
      }
    };

    const timer = window.setInterval(refresh, 30_000);
    window.addEventListener("focus", refresh);

    return () => {
      generation.current += 1;
      window.clearInterval(timer);
      window.removeEventListener("focus", refresh);
    };
  }, [userId, needsMfa, reload]);

  const markRead = async (notification: F24Notification) => {
    if (!userId || notification.recipient_user_id !== userId) return;

    const version = generation.current;

    try {
      if (!notification.read_at) {
        const { data, error } = await f24NotificationClient
          .from("f24_notifications")
          .update({ read_at: new Date().toISOString() })
          .eq("id", notification.id)
          .eq("recipient_user_id", userId)
          .is("read_at", null)
          .select("id")
          .maybeSingle();

        if (error) throw error;
        if (!data) throw new Error("Notification was not updated.");
      }

      if (version === generation.current) {
        setState((previous) => ({
          ...previous,
          error: null,
          rows: previous.rows.map((row) =>
            row.id === notification.id
              ? { ...row, read_at: row.read_at ?? new Date().toISOString() }
              : row,
          ),
        }));
      }
    } catch {
      if (version === generation.current) {
        setState((previous) => ({
          ...previous,
          error: "Could not mark this F24 notification as read. Please refresh.",
        }));
      }
    }
  };

  const visible = !!userId && !needsMfa && state.owner === userId;

  return {
    notifications: visible ? state.rows : [],
    loading: visible && state.loading,
    error: visible ? state.error : null,
    reload,
    markRead,
  };
}
