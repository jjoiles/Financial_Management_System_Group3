import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/integrations/supabase/types";
import { supabase } from "@/integrations/supabase/client";
import type { F24Notification } from "./f24-notifications";

type F24Database = Omit<Database, "public"> & {
  public: Omit<Database["public"], "Tables"> & {
    Tables: Database["public"]["Tables"] & {
      f24_notifications: {
        Row: F24Notification;
        Insert: never;
        Update: { read_at?: string | null };
        Relationships: [];
      };
    };
  };
};

export const f24NotificationClient = supabase as unknown as SupabaseClient<F24Database>;
