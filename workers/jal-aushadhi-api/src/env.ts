import type { OwnerHubDO } from "./owner_hub_do";

export interface EmailSendMessage {
  from: { email: string; name?: string } | string;
  to: string | string[];
  subject: string;
  text: string;
  html?: string;
}

export interface EmailBinding {
  send(message: EmailSendMessage): Promise<unknown>;
}

export interface Env {
  ENVIRONMENT: string;
  PARTNER_MODE_ENABLED: string;
  MIN_APP_VERSION: string;
  MAINTENANCE_MESSAGE?: string;
  EMAIL_FROM: string;
  API_BASE_URL?: string;
  JWT_SECRET: string;
  OTP_PEPPER: string;
  FCM_SERVICE_ACCOUNT_JSON?: string;
  DB: D1Database;
  OWNER_HUB: DurableObjectNamespace<OwnerHubDO>;
  EMAIL?: EmailBinding;
}

export interface AuthenticatedContext {
  userId: string;
  deviceId: string;
  sessionId: string;
  displayName: string;
  email: string;
  timezoneId: string;
}

export interface LinkRow {
  id: string;
  owner_user_id: string;
  partner_user_id: string;
  status: "pending_owner_approval" | "active" | "revoked";
  apply_mode: "propose" | "direct";
  can_view_meds: number;
  can_manage_meds: number;
  can_view_water: number;
  can_manage_water_settings: number;
  can_view_logs: number;
  can_log_on_behalf: number;
  can_receive_alerts: number;
  notify_missed_critical: number;
  notify_missed_standard: number;
  notify_hydration_deficit: number;
  notify_low_stock: number;
  notify_dose_activity: number;
  receiver_priority: "standard" | "urgent";
  receiver_muted: number;
  quiet_start_hhmm: string | null;
  quiet_end_hhmm: string | null;
  created_at_ms: number;
  updated_at_ms: number;
  revoked_at_ms: number | null;
}

export interface MedicineRow {
  id: string;
  owner_user_id: string;
  name: string;
  dosage: string;
  unit: string;
  format: string;
  scheduled_time: string;
  food_timing: string;
  frequency: string;
  current_stock: number;
  refill_threshold: number;
  total_quantity: number;
  is_active: number;
  is_critical: number;
  instructions: string;
  created_at_ms: number;
  updated_at_ms: number;
  deleted_at_ms: number | null;
  server_rev: number;
  last_modified_by_user_id: string;
}

export interface HydrationProfileRow {
  owner_user_id: string;
  body_weight_kg: number;
  calorie_target: number;
  activity_level: "sedentary" | "moderate" | "intense";
  wake_time: string;
  sleep_time: string;
  breakfast_time: string;
  lunch_time: string;
  dinner_time: string;
  pause_before_meal_minutes: number;
  pause_after_meal_minutes: number;
  custom_target_water_ml: number | null;
  timezone_id: string;
  server_rev: number;
  last_modified_by_user_id: string;
  updated_at_ms: number;
}
