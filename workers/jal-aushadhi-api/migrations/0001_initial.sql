-- Jal Aushadhi Partner / Online Mode D1 Schema (0001_initial.sql)
-- Timestamps: UTC epoch milliseconds (INTEGER)
-- IDs: UUID v4 strings (TEXT)
-- Soft deletes: deleted_at_ms (NULL = active)

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  email_normalized TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL CHECK (length(display_name) BETWEEN 1 AND 64),
  timezone_id TEXT NOT NULL DEFAULT 'UTC' CHECK (length(timezone_id) BETWEEN 1 AND 64),
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL,
  deleted_at_ms INTEGER
);

CREATE TABLE IF NOT EXISTS otp_challenges (
  id TEXT PRIMARY KEY,
  email_normalized TEXT NOT NULL,
  purpose TEXT NOT NULL CHECK (purpose IN ('login', 'change_email')),
  user_id TEXT REFERENCES users(id) ON DELETE CASCADE,
  code_hash TEXT NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 5),
  expires_at_ms INTEGER NOT NULL,
  consumed_at_ms INTEGER,
  request_ip_hash TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_otp_email_created ON otp_challenges (email_normalized, created_at_ms);
CREATE INDEX IF NOT EXISTS idx_otp_expires ON otp_challenges (expires_at_ms);

CREATE TABLE IF NOT EXISTS rate_limits (
  bucket_key TEXT PRIMARY KEY,
  window_start_ms INTEGER NOT NULL,
  count INTEGER NOT NULL,
  expires_at_ms INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_rate_limits_expires ON rate_limits (expires_at_ms);

CREATE TABLE IF NOT EXISTS devices (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  platform TEXT NOT NULL CHECK (platform IN ('android')),
  device_label TEXT NOT NULL CHECK (length(device_label) BETWEEN 1 AND 64),
  fcm_token TEXT,
  app_version TEXT NOT NULL,
  last_seen_at_ms INTEGER NOT NULL,
  created_at_ms INTEGER NOT NULL,
  revoked_at_ms INTEGER
);
CREATE INDEX IF NOT EXISTS idx_devices_user_active ON devices (user_id, revoked_at_ms);

CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  refresh_token_hash TEXT NOT NULL UNIQUE,
  expires_at_ms INTEGER NOT NULL,
  rotated_from_id TEXT,
  created_at_ms INTEGER NOT NULL,
  revoked_at_ms INTEGER
);
CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions (user_id, revoked_at_ms);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON sessions (expires_at_ms);

CREATE TABLE IF NOT EXISTS security_action_tokens (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  action TEXT NOT NULL CHECK (action IN ('revoke_all_sessions')),
  token_hash TEXT NOT NULL UNIQUE,
  expires_at_ms INTEGER NOT NULL,
  used_at_ms INTEGER,
  created_at_ms INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_security_tokens_expires ON security_action_tokens (expires_at_ms);

CREATE TABLE IF NOT EXISTS invites (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code_hash TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL CHECK (status IN ('open', 'claimed', 'approved', 'rejected', 'expired', 'revoked')),
  claimed_by_user_id TEXT REFERENCES users(id) ON DELETE CASCADE,
  expires_at_ms INTEGER NOT NULL,
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_invites_owner_created ON invites (owner_user_id, created_at_ms);
CREATE INDEX IF NOT EXISTS idx_invites_expires ON invites (expires_at_ms);

CREATE TABLE IF NOT EXISTS partner_links (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  partner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  status TEXT NOT NULL CHECK (status IN ('pending_owner_approval', 'active', 'revoked')),
  apply_mode TEXT NOT NULL DEFAULT 'propose' CHECK (apply_mode IN ('propose', 'direct')),
  can_view_meds INTEGER NOT NULL DEFAULT 1 CHECK (can_view_meds IN (0, 1)),
  can_manage_meds INTEGER NOT NULL DEFAULT 0 CHECK (can_manage_meds IN (0, 1)),
  can_view_water INTEGER NOT NULL DEFAULT 1 CHECK (can_view_water IN (0, 1)),
  can_manage_water_settings INTEGER NOT NULL DEFAULT 0 CHECK (can_manage_water_settings IN (0, 1)),
  can_view_logs INTEGER NOT NULL DEFAULT 1 CHECK (can_view_logs IN (0, 1)),
  can_log_on_behalf INTEGER NOT NULL DEFAULT 0 CHECK (can_log_on_behalf IN (0, 1)),
  can_receive_alerts INTEGER NOT NULL DEFAULT 1 CHECK (can_receive_alerts IN (0, 1)),
  notify_missed_critical INTEGER NOT NULL DEFAULT 1 CHECK (notify_missed_critical IN (0, 1)),
  notify_missed_standard INTEGER NOT NULL DEFAULT 0 CHECK (notify_missed_standard IN (0, 1)),
  notify_hydration_deficit INTEGER NOT NULL DEFAULT 1 CHECK (notify_hydration_deficit IN (0, 1)),
  notify_low_stock INTEGER NOT NULL DEFAULT 1 CHECK (notify_low_stock IN (0, 1)),
  notify_dose_activity INTEGER NOT NULL DEFAULT 0 CHECK (notify_dose_activity IN (0, 1)),
  receiver_priority TEXT NOT NULL DEFAULT 'standard' CHECK (receiver_priority IN ('standard', 'urgent')),
  receiver_muted INTEGER NOT NULL DEFAULT 0 CHECK (receiver_muted IN (0, 1)),
  quiet_start_hhmm TEXT,
  quiet_end_hhmm TEXT,
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL,
  revoked_at_ms INTEGER,
  UNIQUE (owner_user_id, partner_user_id),
  CHECK (owner_user_id <> partner_user_id)
);
CREATE INDEX IF NOT EXISTS idx_links_owner_status ON partner_links (owner_user_id, status);
CREATE INDEX IF NOT EXISTS idx_links_partner_status ON partner_links (partner_user_id, status);

CREATE TABLE IF NOT EXISTS hydration_profiles (
  owner_user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  body_weight_kg REAL NOT NULL CHECK (body_weight_kg BETWEEN 30.0 AND 200.0),
  calorie_target INTEGER NOT NULL CHECK (calorie_target BETWEEN 1000 AND 5000),
  activity_level TEXT NOT NULL CHECK (activity_level IN ('sedentary', 'moderate', 'intense')),
  wake_time TEXT NOT NULL,
  sleep_time TEXT NOT NULL,
  breakfast_time TEXT NOT NULL,
  lunch_time TEXT NOT NULL,
  dinner_time TEXT NOT NULL,
  pause_before_meal_minutes INTEGER NOT NULL DEFAULT 30 CHECK (pause_before_meal_minutes BETWEEN 0 AND 120),
  pause_after_meal_minutes INTEGER NOT NULL DEFAULT 45 CHECK (pause_after_meal_minutes BETWEEN 0 AND 120),
  custom_target_water_ml INTEGER CHECK (custom_target_water_ml IS NULL OR custom_target_water_ml BETWEEN 500 AND 6000),
  timezone_id TEXT NOT NULL DEFAULT 'UTC',
  server_rev INTEGER NOT NULL,
  last_modified_by_user_id TEXT NOT NULL,
  updated_at_ms INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS medicines (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
  dosage TEXT NOT NULL CHECK (length(dosage) BETWEEN 1 AND 40),
  unit TEXT NOT NULL CHECK (length(unit) BETWEEN 1 AND 24),
  format TEXT NOT NULL CHECK (length(format) BETWEEN 1 AND 24),
  scheduled_time TEXT NOT NULL,
  food_timing TEXT NOT NULL,
  frequency TEXT NOT NULL,
  current_stock INTEGER NOT NULL CHECK (current_stock BETWEEN 0 AND 100000),
  refill_threshold INTEGER NOT NULL CHECK (refill_threshold BETWEEN 0 AND 100000),
  total_quantity INTEGER NOT NULL CHECK (total_quantity BETWEEN 0 AND 100000),
  is_active INTEGER NOT NULL CHECK (is_active IN (0, 1)),
  is_critical INTEGER NOT NULL CHECK (is_critical IN (0, 1)),
  instructions TEXT NOT NULL DEFAULT '' CHECK (length(instructions) <= 500),
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL,
  deleted_at_ms INTEGER,
  server_rev INTEGER NOT NULL,
  last_modified_by_user_id TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_medicines_owner_rev ON medicines (owner_user_id, server_rev);
CREATE INDEX IF NOT EXISTS idx_medicines_owner_active ON medicines (owner_user_id, deleted_at_ms, is_active);

CREATE TABLE IF NOT EXISTS change_proposals (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  proposed_by_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  entity_type TEXT NOT NULL CHECK (entity_type IN ('medicine', 'hydration_profile')),
  entity_id TEXT,
  action TEXT NOT NULL CHECK (action IN ('create', 'update', 'delete')),
  base_rev INTEGER,
  payload_json TEXT NOT NULL CHECK (length(payload_json) <= 8192),
  status TEXT NOT NULL CHECK (status IN ('pending', 'stale', 'approved', 'rejected', 'expired', 'withdrawn')),
  reminder_sent_at_ms INTEGER,
  expires_at_ms INTEGER NOT NULL,
  decided_at_ms INTEGER,
  decided_by_user_id TEXT,
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_proposals_owner_status ON change_proposals (owner_user_id, status, expires_at_ms);

CREATE TABLE IF NOT EXISTS dose_logs (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  medicine_id TEXT NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,
  medicine_name TEXT NOT NULL,
  dosage TEXT NOT NULL,
  unit TEXT NOT NULL,
  action TEXT NOT NULL CHECK (action IN ('taken', 'snooze', 'skip')),
  scheduled_slot_ms INTEGER,
  timestamp_ms INTEGER NOT NULL,
  notes TEXT CHECK (notes IS NULL OR length(notes) <= 300),
  logged_by_user_id TEXT NOT NULL,
  stock_delta INTEGER NOT NULL DEFAULT 0,
  server_rev INTEGER NOT NULL,
  created_at_ms INTEGER NOT NULL,
  deleted_at_ms INTEGER
);
CREATE INDEX IF NOT EXISTS idx_dose_logs_owner_rev ON dose_logs (owner_user_id, server_rev);
CREATE INDEX IF NOT EXISTS idx_dose_logs_owner_ts ON dose_logs (owner_user_id, timestamp_ms);
CREATE INDEX IF NOT EXISTS idx_dose_logs_med_slot ON dose_logs (owner_user_id, medicine_id, scheduled_slot_ms);

CREATE TABLE IF NOT EXISTS water_logs (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  amount_ml INTEGER NOT NULL CHECK (amount_ml BETWEEN 1 AND 5000),
  timestamp_ms INTEGER NOT NULL,
  meal_context TEXT NOT NULL CHECK (length(meal_context) <= 64),
  logged_by_user_id TEXT NOT NULL,
  server_rev INTEGER NOT NULL,
  created_at_ms INTEGER NOT NULL,
  deleted_at_ms INTEGER
);
CREATE INDEX IF NOT EXISTS idx_water_logs_owner_rev ON water_logs (owner_user_id, server_rev);
CREATE INDEX IF NOT EXISTS idx_water_logs_owner_ts ON water_logs (owner_user_id, timestamp_ms);

CREATE TABLE IF NOT EXISTS audit_logs (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  actor_user_id TEXT NOT NULL,
  actor_display_name TEXT NOT NULL,
  entity_type TEXT NOT NULL CHECK (entity_type IN ('medicine', 'hydration_profile', 'partner_link', 'dose_log', 'water_log', 'proposal')),
  entity_id TEXT NOT NULL,
  action TEXT NOT NULL,
  before_json TEXT,
  after_json TEXT,
  created_at_ms INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_audit_owner_created ON audit_logs (owner_user_id, created_at_ms);

CREATE TABLE IF NOT EXISTS alerts (
  id TEXT PRIMARY KEY,
  owner_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  recipient_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  link_id TEXT REFERENCES partner_links(id) ON DELETE CASCADE,
  alert_type TEXT NOT NULL CHECK (alert_type IN (
    'missed_dose_30m', 'missed_dose_60m', 'dose_taken_late', 'dose_activity',
    'low_stock', 'hydration_deficit', 'manual_nudge',
    'remote_edit_applied', 'proposal_created', 'proposal_reminder',
    'proposal_decided', 'partner_claimed', 'partner_approved', 'partner_revoked'
  )),
  dedup_key TEXT NOT NULL,
  entity_id TEXT,
  title TEXT NOT NULL CHECK (length(title) <= 120),
  body TEXT NOT NULL CHECK (length(body) <= 240),
  redacted_body TEXT NOT NULL CHECK (length(redacted_body) <= 120),
  delivered_at_ms INTEGER,
  read_at_ms INTEGER,
  created_at_ms INTEGER NOT NULL,
  UNIQUE (recipient_user_id, dedup_key)
);
CREATE INDEX IF NOT EXISTS idx_alerts_recipient_created ON alerts (recipient_user_id, created_at_ms);
CREATE INDEX IF NOT EXISTS idx_alerts_created ON alerts (created_at_ms);

CREATE TABLE IF NOT EXISTS idempotency_keys (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  idem_key TEXT NOT NULL,
  request_hash TEXT NOT NULL,
  response_status INTEGER NOT NULL,
  response_json TEXT NOT NULL,
  expires_at_ms INTEGER NOT NULL,
  PRIMARY KEY (user_id, idem_key)
);
CREATE INDEX IF NOT EXISTS idx_idem_expires ON idempotency_keys (expires_at_ms);
