export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "14.17"
  }
  public: {
    Tables: {
      f5_audit_records: {
        Row: {
          actor_user_id: string | null
          attempts: number
          delivered_at: string | null
          event_type: string
          id: string
          last_error_code: string | null
          message: string
          metadata: NonNullable<Json>
          occurred_at: string
          recipient_user_id: string
          request_id: string
        }
        ComputedFields: never
        Insert: {
          actor_user_id?: string | null
          attempts?: number
          delivered_at?: string | null
          event_type: string
          id?: string
          last_error_code?: string | null
          message: string
          metadata: NonNullable<Json>
          occurred_at?: string
          recipient_user_id: string
          request_id: string
        }
        Update: {
          actor_user_id?: string | null
          attempts?: number
          delivered_at?: string | null
          event_type?: string
          id?: string
          last_error_code?: string | null
          message?: string
          metadata?: NonNullable<Json>
          occurred_at?: string
          recipient_user_id?: string
          request_id?: string
        }
        Relationships: []
      }
      f6_link_jobs: {
        Row: {
          attempts: number
          completed_at: string | null
          generation: number
          last_error_code: string | null
          next_attempt_at: string
          queued_at: string
          request_id: string
        }
        ComputedFields: never
        Insert: {
          attempts?: number
          completed_at?: string | null
          generation?: number
          last_error_code?: string | null
          next_attempt_at?: string
          queued_at?: string
          request_id: string
        }
        Update: {
          attempts?: number
          completed_at?: string | null
          generation?: number
          last_error_code?: string | null
          next_attempt_at?: string
          queued_at?: string
          request_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "f6_link_jobs_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: true
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      financial_requests: {
        Row: {
          amount: number
          created_at: string
          department: string
          description: string
          funding_source: Database["public"]["Enums"]["funding_source"]
          grant_number: string | null
          id: string
          metadata: NonNullable<Json>
          needed_by: string
          principal_investigator: string | null
          priority: Database["public"]["Enums"]["request_priority"]
          request_number: string
          requester_email: string
          requester_profile_id: string | null
          routed_to: string | null
          status: Database["public"]["Enums"]["request_status"]
          title: string
          university_program: string | null
          updated_at: string
          user_id: string
          workflow_triggered_at: string | null
        }
        ComputedFields: never
        Insert: {
          amount: number
          created_at?: string
          department: string
          description: string
          funding_source: Database["public"]["Enums"]["funding_source"]
          grant_number?: string | null
          id?: string
          metadata?: NonNullable<Json>
          needed_by: string
          principal_investigator?: string | null
          priority?: Database["public"]["Enums"]["request_priority"]
          request_number?: string
          requester_email: string
          requester_profile_id?: string | null
          routed_to?: string | null
          status?: Database["public"]["Enums"]["request_status"]
          title: string
          university_program?: string | null
          updated_at?: string
          user_id: string
          workflow_triggered_at?: string | null
        }
        Update: {
          amount?: number
          created_at?: string
          department?: string
          description?: string
          funding_source?: Database["public"]["Enums"]["funding_source"]
          grant_number?: string | null
          id?: string
          metadata?: NonNullable<Json>
          needed_by?: string
          principal_investigator?: string | null
          priority?: Database["public"]["Enums"]["request_priority"]
          request_number?: string
          requester_email?: string
          requester_profile_id?: string | null
          routed_to?: string | null
          status?: Database["public"]["Enums"]["request_status"]
          title?: string
          university_program?: string | null
          updated_at?: string
          user_id?: string
          workflow_triggered_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "financial_requests_requester_profile_id_fkey"
            columns: ["requester_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          created_at: string
          department: string | null
          display_name: string
          id: string
          phone: string | null
          title: string | null
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          department?: string | null
          display_name?: string
          id?: string
          phone?: string | null
          title?: string | null
          updated_at?: string
          user_id: string
        }
        Update: {
          created_at?: string
          department?: string | null
          display_name?: string
          id?: string
          phone?: string | null
          title?: string | null
          updated_at?: string
          user_id?: string
        }
        Relationships: []
      }
      request_attachments: {
        Row: {
          content_type: string | null
          created_at: string
          file_name: string
          file_path: string
          file_size: number | null
          id: string
          request_id: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          content_type?: string | null
          created_at?: string
          file_name: string
          file_path: string
          file_size?: number | null
          id?: string
          request_id: string
          user_id: string
        }
        Update: {
          content_type?: string | null
          created_at?: string
          file_name?: string
          file_path?: string
          file_size?: number | null
          id?: string
          request_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "request_attachments_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      request_links: {
        Row: {
          created_at: string
          id: string
          link_type: string
          linked_request_id: string
          reason: string
          request_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          link_type: string
          linked_request_id: string
          reason: string
          request_id: string
        }
        Update: {
          created_at?: string
          id?: string
          link_type?: string
          linked_request_id?: string
          reason?: string
          request_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "request_links_linked_request_id_fkey"
            columns: ["linked_request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "request_links_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      requester_status_notifications: {
        Row: {
          created_at: string
          id: string
          new_status: Database["public"]["Enums"]["request_status"]
          previous_status: Database["public"]["Enums"]["request_status"] | null
          read_at: string | null
          recipient_user_id: string
          request_id: string
          request_number: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          new_status: Database["public"]["Enums"]["request_status"]
          previous_status?: Database["public"]["Enums"]["request_status"] | null
          read_at?: string | null
          recipient_user_id: string
          request_id: string
          request_number: string
        }
        Update: {
          created_at?: string
          id?: string
          new_status?: Database["public"]["Enums"]["request_status"]
          previous_status?: Database["public"]["Enums"]["request_status"] | null
          read_at?: string | null
          recipient_user_id?: string
          request_id?: string
          request_number?: string
        }
        Relationships: [
          {
            foreignKeyName: "requester_status_notifications_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      reviewer_notification_events: {
        Row: {
          created_at: string
          event_order: number
          failure_code: string | null
          id: string
          outcome: string
          reason: string
          recipient_count: number
          request_id: string
          request_number: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          event_order?: never
          failure_code?: string | null
          id?: string
          outcome?: string
          reason: string
          recipient_count?: number
          request_id: string
          request_number: string
        }
        Update: {
          created_at?: string
          event_order?: never
          failure_code?: string | null
          id?: string
          outcome?: string
          reason?: string
          recipient_count?: number
          request_id?: string
          request_number?: string
        }
        Relationships: [
          {
            foreignKeyName: "reviewer_notification_events_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      reviewer_notifications: {
        Row: {
          created_at: string
          event_id: string
          id: string
          read_at: string | null
          reason: string
          recipient_user_id: string
          request_id: string
          request_number: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          event_id: string
          id?: string
          read_at?: string | null
          reason: string
          recipient_user_id: string
          request_id: string
          request_number: string
        }
        Update: {
          created_at?: string
          event_id?: string
          id?: string
          read_at?: string | null
          reason?: string
          recipient_user_id?: string
          request_id?: string
          request_number?: string
        }
        Relationships: [
          {
            foreignKeyName: "reviewer_notifications_event_id_fkey"
            columns: ["event_id"]
            isOneToOne: false
            referencedRelation: "reviewer_notification_events"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reviewer_notifications_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      user_roles: {
        Row: {
          created_at: string
          id: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
        }
        Update: {
          created_at?: string
          id?: string
          role?: Database["public"]["Enums"]["app_role"]
          user_id?: string
        }
        Relationships: []
      }
      workflow_events: {
        Row: {
          actor_user_id: string | null
          audit_record_id: string | null
          created_at: string
          event_type: string
          id: string
          message: string
          metadata: NonNullable<Json>
          request_id: string
        }
        ComputedFields: never
        Insert: {
          actor_user_id?: string | null
          audit_record_id?: string | null
          created_at?: string
          event_type: string
          id?: string
          message: string
          metadata?: NonNullable<Json>
          request_id: string
        }
        Update: {
          actor_user_id?: string | null
          audit_record_id?: string | null
          created_at?: string
          event_type?: string
          id?: string
          message?: string
          metadata?: NonNullable<Json>
          request_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "workflow_events_audit_record_id_fkey"
            columns: ["audit_record_id"]
            isOneToOne: false
            referencedRelation: "f5_audit_records"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "workflow_events_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "financial_requests"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      f10_deliver_reviewer_event: {
        Args: { _event_id: string }
        Returns: string
      }
      f10_retry_reviewer_event: { Args: { _event_id: string }; Returns: string }
      f10_reviewer_access: {
        Args: Record<PropertyKey, never>
        Returns: boolean
      }
      f5_deliver_audit_record: { Args: { _id: string }; Returns: boolean }
      f5_record_audit: {
        Args: {
          _actor: string
          _event: string
          _message: string
          _metadata: Json
          _request: string
        }
        Returns: undefined
      }
      f5_retry_audit_records: { Args: { _limit?: number }; Returns: Json }
      f5_tracked_fields: { Args: Record<PropertyKey, never>; Returns: string[] }
      f6_add_link: {
        Args: { _a: string; _b: string; _reason: string; _type: string }
        Returns: undefined
      }
      f6_process_request_links: {
        Args: { _request: string }
        Returns: undefined
      }
      f6_retry_link_jobs: { Args: { _limit?: number }; Returns: Json }
      has_role: {
        Args: {
          _role: Database["public"]["Enums"]["app_role"]
          _user_id: string
        }
        Returns: boolean
      }
      is_admin_or_reviewer: { Args: { _user_id: string }; Returns: boolean }
    }
    Enums: {
      app_role: "admin" | "reviewer" | "leadership" | "requester"
      funding_source: "department" | "research" | "university"
      request_priority: "low" | "medium" | "high"
      request_status:
        | "submitted"
        | "under_review"
        | "approved"
        | "rejected"
        | "completed"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {
      app_role: ["admin", "reviewer", "leadership", "requester"],
      funding_source: ["department", "research", "university"],
      request_priority: ["low", "medium", "high"],
      request_status: [
        "submitted",
        "under_review",
        "approved",
        "rejected",
        "completed",
      ],
    },
  },
} as const
