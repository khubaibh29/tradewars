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
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      admins: {
        Row: {
          user_id: string
        }
        ComputedFields: never
        Insert: {
          user_id: string
        }
        Update: {
          user_id?: string
        }
        Relationships: []
      }
      companies: {
        Row: {
          id: number
          name: string
          prev_price: number | null
          price: number | null
          sector: string
          start_price: number | null
        }
        ComputedFields: never
        Insert: {
          id?: number
          name: string
          prev_price?: number | null
          price?: number | null
          sector: string
          start_price?: number | null
        }
        Update: {
          id?: number
          name?: string
          prev_price?: number | null
          price?: number | null
          sector?: string
          start_price?: number | null
        }
        Relationships: []
      }
      game_state: {
        Row: {
          baseline_round: number
          ends_at: string | null
          grace_seconds: number
          headline: string
          id: number
          round: number
          starting_cash: number
          status: string
          total_rounds: number
        }
        ComputedFields: never
        Insert: {
          baseline_round?: number
          ends_at?: string | null
          grace_seconds?: number
          headline?: string
          id?: number
          round?: number
          starting_cash?: number
          status?: string
          total_rounds?: number
        }
        Update: {
          baseline_round?: number
          ends_at?: string | null
          grace_seconds?: number
          headline?: string
          id?: number
          round?: number
          starting_cash?: number
          status?: string
          total_rounds?: number
        }
        Relationships: []
      }
      holdings: {
        Row: {
          company_id: number
          shares: number
          team_id: string
        }
        ComputedFields: never
        Insert: {
          company_id: number
          shares: number
          team_id: string
        }
        Update: {
          company_id?: number
          shares?: number
          team_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "holdings_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "holdings_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      round_results: {
        Row: {
          cash: number
          holdings_value: number
          round: number
          team_id: string
          total: number
        }
        ComputedFields: never
        Insert: {
          cash: number
          holdings_value: number
          round: number
          team_id: string
          total: number
        }
        Update: {
          cash?: number
          holdings_value?: number
          round?: number
          team_id?: string
          total?: number
        }
        Relationships: [
          {
            foreignKeyName: "round_results_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      rounds: {
        Row: {
          headline: string
          round: number
          started_at: string
        }
        ComputedFields: never
        Insert: {
          headline?: string
          round: number
          started_at?: string
        }
        Update: {
          headline?: string
          round?: number
          started_at?: string
        }
        Relationships: []
      }
      teams: {
        Row: {
          cash: number
          id: string
          name: string
          username: string
        }
        ComputedFields: never
        Insert: {
          cash: number
          id: string
          name: string
          username: string
        }
        Update: {
          cash?: number
          id?: string
          name?: string
          username?: string
        }
        Relationships: []
      }
      trades: {
        Row: {
          amount: number
          company_id: number
          created_at: string
          id: number
          price: number
          round: number
          shares: number
          side: string
          team_id: string
        }
        ComputedFields: never
        Insert: {
          amount: number
          company_id: number
          created_at?: string
          id?: number
          price: number
          round: number
          shares: number
          side: string
          team_id: string
        }
        Update: {
          amount?: number
          company_id?: number
          created_at?: string
          id?: number
          price?: number
          round?: number
          shares?: number
          side?: string
          team_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "trades_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "trades_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      admin_add_company: {
        Args: { p_name: string; p_price: number; p_sector: string }
        Returns: undefined
      }
      admin_close_round: {
        Args: Record<PropertyKey, never>
        Returns: undefined
      }
      admin_delete_company: { Args: { p_id: number }; Returns: undefined }
      admin_extend_round: { Args: { p_minutes: number }; Returns: undefined }
      admin_leaderboard: {
        Args: Record<PropertyKey, never>
        Returns: {
          cash: number
          holdings_value: number
          team_name: string
          total: number
        }[]
      }
      admin_reset_game: { Args: Record<PropertyKey, never>; Returns: undefined }
      admin_round_results: {
        Args: Record<PropertyKey, never>
        Returns: {
          cash: number
          holdings_value: number
          round_no: number
          team_name: string
          total: number
        }[]
      }
      admin_set_headline: { Args: { p_text: string }; Returns: undefined }
      admin_set_prices: { Args: { p: Json }; Returns: undefined }
      admin_start_round: { Args: { p_minutes?: number }; Returns: undefined }
      admin_update_company: {
        Args: { p_id: number; p_name: string; p_sector: string }
        Returns: undefined
      }
      is_admin: { Args: Record<PropertyKey, never>; Returns: boolean }
      my_role: { Args: Record<PropertyKey, never>; Returns: string }
      place_order: {
        Args: { p_amount: number; p_company: number; p_side: string }
        Returns: Json
      }
      server_time: { Args: Record<PropertyKey, never>; Returns: string }
      take_snapshot: { Args: { r: number }; Returns: undefined }
    }
    Enums: {
      [_ in never]: never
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
    Enums: {},
  },
} as const
