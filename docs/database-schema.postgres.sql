-- Mock Interview Platform - PostgreSQL schema draft
-- Run on an empty PostgreSQL database to inspect the proposed structure.
-- Requires PostgreSQL 13+.

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS citext;

DO $$ BEGIN CREATE TYPE user_role AS ENUM ('ADMIN', 'CANDIDATE', 'INTERVIEWER'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE interviewer_status AS ENUM ('PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'SUSPENDED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE slot_status AS ENUM ('AVAILABLE', 'LOCKED', 'BOOKED', 'BLOCKED', 'CANCELLED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE booking_status AS ENUM ('PENDING_PAYMENT', 'CONFIRMED', 'IN_PROGRESS', 'AWAITING_FEEDBACK', 'COMPLETED', 'CANCELLED', 'REFUNDED', 'NO_SHOW', 'DISPUTED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE reschedule_status AS ENUM ('PENDING', 'ACCEPTED', 'REJECTED', 'EXPIRED', 'CANCELLED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE wallet_owner_type AS ENUM ('CANDIDATE', 'INTERVIEWER', 'PLATFORM'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE wallet_tx_type AS ENUM ('TOPUP', 'BOOKING_DEBIT', 'BOOKING_CREDIT', 'WITHDRAWAL', 'REFUND', 'COMMISSION', 'MANUAL_CREDIT', 'MANUAL_DEBIT', 'SETTLE_PENDING', 'REVERSAL'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE payment_status AS ENUM ('PENDING', 'SUCCESS', 'FAILED', 'CANCELLED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE commission_status AS ENUM ('PENDING', 'SETTLED', 'REVERSED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE withdrawal_status AS ENUM ('PENDING', 'PROCESSING', 'COMPLETED', 'REJECTED', 'CANCELLED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE stt_status AS ENUM ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE report_status AS ENUM ('OPEN', 'RESOLVED', 'DISMISSED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE review_change_type AS ENUM ('EDIT_COMMENT', 'HIDE', 'UNHIDE', 'DELETE'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE notification_type AS ENUM ('BOOKING_CONFIRMED', 'BOOKING_CANCELLED', 'SESSION_REMINDER', 'FEEDBACK_READY', 'TRANSCRIPT_READY', 'WITHDRAWAL_PROCESSED', 'PAYMENT_SUCCESS', 'APPROVAL_RESULT', 'RESCHEDULE_UPDATE', 'DISPUTE_UPDATE'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE email_status AS ENUM ('PENDING', 'SENT', 'FAILED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE job_status AS ENUM ('PENDING', 'PROCESSING', 'SENT', 'COMPLETED', 'FAILED', 'CANCELLED'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email CITEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  phone TEXT,
  avatar_url TEXT,
  locale VARCHAR(10) NOT NULL DEFAULT 'vi',
  target_role TEXT,
  seniority_level TEXT,
  main_goal TEXT,
  resume_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  completed_profile BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS user_roles (
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role user_role NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, role)
);

CREATE TABLE IF NOT EXISTS refresh_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  device_info JSONB,
  ip_address INET,
  user_agent TEXT,
  expires_at TIMESTAMPTZ NOT NULL,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS uploaded_files (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id UUID REFERENCES users(id) ON DELETE SET NULL,
  storage_key TEXT NOT NULL UNIQUE,
  original_name TEXT,
  mime_type TEXT,
  size_bytes BIGINT,
  purpose TEXT NOT NULL,
  is_private BOOLEAN NOT NULL DEFAULT TRUE,
  virus_scan_status TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS interviewer_profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  bio TEXT NOT NULL,
  expertise TEXT[] NOT NULL DEFAULT '{}',
  years_of_exp INT NOT NULL CHECK (years_of_exp BETWEEN 0 AND 50),
  price_per_slot_win INT NOT NULL CHECK (price_per_slot_win > 0),
  cv_file_id UUID REFERENCES uploaded_files(id) ON DELETE SET NULL,
  current_company TEXT,
  job_title TEXT,
  interview_types TEXT[] NOT NULL DEFAULT '{}',
  languages TEXT[] NOT NULL DEFAULT ARRAY['vi'],
  timezone TEXT NOT NULL,
  linkedin_url TEXT,
  status interviewer_status NOT NULL DEFAULT 'PENDING_APPROVAL',
  rejection_reason TEXT,
  approved_at TIMESTAMPTZ,
  approved_by UUID REFERENCES users(id) ON DELETE SET NULL,
  suspended_at TIMESTAMPTZ,
  suspended_by UUID REFERENCES users(id) ON DELETE SET NULL,
  avg_rating NUMERIC(3,2),
  total_reviews INT NOT NULL DEFAULT 0,
  cancellation_count INT NOT NULL DEFAULT 0,
  no_show_count INT NOT NULL DEFAULT 0,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS interviewer_profile_versions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  interviewer_profile_id UUID NOT NULL REFERENCES interviewer_profiles(id) ON DELETE CASCADE,
  version INT NOT NULL,
  payload JSONB NOT NULL,
  status interviewer_status NOT NULL,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  reviewed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  rejection_reason TEXT,
  UNIQUE (interviewer_profile_id, version)
);

CREATE TABLE IF NOT EXISTS availability_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
  start_hour INT NOT NULL CHECK (start_hour BETWEEN 0 AND 23),
  start_minute INT NOT NULL CHECK (start_minute IN (0, 30)),
  duration_minutes INT NOT NULL DEFAULT 60 CHECK (duration_minutes > 0),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (interviewer_id, day_of_week, start_hour, start_minute)
);

CREATE TABLE IF NOT EXISTS availability_exceptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  blocked_date DATE NOT NULL,
  reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (interviewer_id, blocked_date)
);

CREATE TABLE IF NOT EXISTS available_slots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  start_at TIMESTAMPTZ NOT NULL,
  end_at TIMESTAMPTZ NOT NULL,
  status slot_status NOT NULL DEFAULT 'AVAILABLE',
  locked_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  locked_until TIMESTAMPTZ,
  source_template_id UUID REFERENCES availability_templates(id) ON DELETE SET NULL,
  version INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (end_at > start_at),
  UNIQUE (interviewer_id, start_at)
);

CREATE TABLE IF NOT EXISTS bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  candidate_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  status booking_status NOT NULL DEFAULT 'PENDING_PAYMENT',
  start_at TIMESTAMPTZ NOT NULL,
  end_at TIMESTAMPTZ NOT NULL,
  amount_win INT NOT NULL CHECK (amount_win >= 0),
  candidate_notes TEXT,
  resume_file_id UUID REFERENCES uploaded_files(id) ON DELETE SET NULL,
  jd_file_id UUID REFERENCES uploaded_files(id) ON DELETE SET NULL,
  target_company TEXT,
  target_role TEXT,
  seniority_level TEXT,
  interview_type TEXT,
  goals TEXT,
  meeting_room_id UUID UNIQUE,
  cancelled_at TIMESTAMPTZ,
  cancelled_by UUID REFERENCES users(id) ON DELETE SET NULL,
  cancellation_reason TEXT,
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (end_at > start_at),
  CHECK (candidate_id <> interviewer_id)
);

CREATE TABLE IF NOT EXISTS booking_slots (
  booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  slot_id UUID NOT NULL UNIQUE REFERENCES available_slots(id) ON DELETE RESTRICT,
  PRIMARY KEY (booking_id, slot_id)
);

CREATE TABLE IF NOT EXISTS booking_status_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  from_status booking_status,
  to_status booking_status NOT NULL,
  changed_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  reason TEXT,
  metadata JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS reschedule_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  proposed_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  new_slot_id UUID NOT NULL REFERENCES available_slots(id) ON DELETE RESTRICT,
  reason TEXT,
  status reschedule_status NOT NULL DEFAULT 'PENDING',
  expires_at TIMESTAMPTZ NOT NULL,
  responded_by UUID REFERENCES users(id) ON DELETE SET NULL,
  responded_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS reschedule_one_pending_per_booking
  ON reschedule_requests (booking_id)
  WHERE status = 'PENDING';

CREATE TABLE IF NOT EXISTS wallets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  owner_type wallet_owner_type NOT NULL,
  available_win INT NOT NULL DEFAULT 0 CHECK (available_win >= 0),
  pending_win INT NOT NULL DEFAULT 0 CHECK (pending_win >= 0),
  locked_win INT NOT NULL DEFAULT 0 CHECK (locked_win >= 0),
  currency_code TEXT NOT NULL DEFAULT 'WIN',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (owner_id, owner_type)
);

CREATE TABLE IF NOT EXISTS wallet_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  wallet_id UUID NOT NULL REFERENCES wallets(id) ON DELETE RESTRICT,
  type wallet_tx_type NOT NULL,
  amount_win INT NOT NULL,
  balance_available_after INT NOT NULL CHECK (balance_available_after >= 0),
  balance_pending_after INT NOT NULL CHECK (balance_pending_after >= 0),
  balance_locked_after INT NOT NULL CHECK (balance_locked_after >= 0),
  reference_type TEXT,
  reference_id UUID,
  idempotency_key TEXT NOT NULL UNIQUE,
  description TEXT NOT NULL,
  metadata JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS currency_configs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  country TEXT NOT NULL,
  local_currency TEXT NOT NULL,
  local_per_win INT NOT NULL CHECK (local_per_win > 0),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (country, local_currency)
);

CREATE TABLE IF NOT EXISTS topup_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  candidate_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  wallet_id UUID NOT NULL REFERENCES wallets(id) ON DELETE RESTRICT,
  amount_local INT NOT NULL CHECK (amount_local > 0),
  amount_win INT NOT NULL CHECK (amount_win > 0),
  country TEXT NOT NULL,
  local_currency TEXT NOT NULL DEFAULT 'VND',
  exchange_rate INT NOT NULL CHECK (exchange_rate > 0),
  gateway TEXT NOT NULL,
  gateway_order_id TEXT NOT NULL UNIQUE,
  gateway_transaction_id TEXT UNIQUE,
  idempotency_key TEXT NOT NULL UNIQUE,
  status payment_status NOT NULL DEFAULT 'PENDING',
  raw_webhook_payload JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS payment_webhook_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  gateway TEXT NOT NULL,
  event_id TEXT NOT NULL,
  gateway_order_id TEXT,
  signature_valid BOOLEAN NOT NULL DEFAULT FALSE,
  raw_payload JSONB NOT NULL,
  processed_at TIMESTAMPTZ,
  processing_error TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (gateway, event_id)
);

CREATE TABLE IF NOT EXISTS commission_configs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  rate NUMERIC(5,4) NOT NULL CHECK (rate >= 0 AND rate <= 1),
  description TEXT,
  effective_from TIMESTAMPTZ NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS commission_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE RESTRICT,
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  gross_win INT NOT NULL CHECK (gross_win >= 0),
  platform_fee_win INT NOT NULL CHECK (platform_fee_win >= 0),
  interviewer_earning_win INT NOT NULL CHECK (interviewer_earning_win >= 0),
  commission_rate_snapshot NUMERIC(5,4) NOT NULL,
  status commission_status NOT NULL DEFAULT 'PENDING',
  settled_at TIMESTAMPTZ,
  reversed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS platform_ledger_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID UNIQUE REFERENCES bookings(id) ON DELETE RESTRICT,
  commission_entry_id UUID REFERENCES commission_entries(id) ON DELETE SET NULL,
  amount_win INT NOT NULL,
  commission_rate_snapshot NUMERIC(5,4),
  type TEXT NOT NULL,
  metadata JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS saved_bank_accounts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  bank_name TEXT NOT NULL,
  account_number TEXT NOT NULL,
  account_name TEXT NOT NULL,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS withdrawal_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  wallet_id UUID NOT NULL REFERENCES wallets(id) ON DELETE RESTRICT,
  amount_win INT NOT NULL CHECK (amount_win > 0),
  amount_local INT NOT NULL CHECK (amount_local > 0),
  exchange_rate_snapshot INT NOT NULL CHECK (exchange_rate_snapshot > 0),
  bank_info JSONB NOT NULL,
  status withdrawal_status NOT NULL DEFAULT 'PENDING',
  window_key TEXT NOT NULL,
  processed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  processed_at TIMESTAMPTZ,
  rejection_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS withdrawal_one_active_request_per_interviewer
  ON withdrawal_requests (interviewer_id)
  WHERE status IN ('PENDING', 'PROCESSING');

CREATE TABLE IF NOT EXISTS interview_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE CASCADE,
  room_id UUID NOT NULL UNIQUE,
  started_at TIMESTAMPTZ,
  ended_at TIMESTAMPTZ,
  duration_secs INT,
  recording_storage_key TEXT,
  transcript JSONB,
  transcript_highlights JSONB,
  is_transcript_ready BOOLEAN NOT NULL DEFAULT FALSE,
  stt_status stt_status NOT NULL DEFAULT 'PENDING',
  interviewer_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS session_join_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES interview_sessions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role user_role NOT NULL,
  joined_at TIMESTAMPTZ,
  left_at TIMESTAMPTZ,
  connection_metadata JSONB
);

CREATE TABLE IF NOT EXISTS session_feedbacks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL UNIQUE REFERENCES interview_sessions(id) ON DELETE CASCADE,
  strengths TEXT NOT NULL,
  improvements TEXT NOT NULL,
  advice TEXT,
  interviewer_rating INT NOT NULL CHECK (interviewer_rating BETWEEN 1 AND 5),
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS recording_chunks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES interview_sessions(id) ON DELETE CASCADE,
  chunk_index INT NOT NULL,
  storage_key TEXT NOT NULL UNIQUE,
  uploaded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (session_id, chunk_index)
);

CREATE TABLE IF NOT EXISTS session_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID REFERENCES interview_sessions(id) ON DELETE SET NULL,
  booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  reporter_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  reporter_role user_role NOT NULL,
  reason TEXT NOT NULL,
  description TEXT,
  status report_status NOT NULL DEFAULT 'OPEN',
  resolved_by UUID REFERENCES users(id) ON DELETE SET NULL,
  resolved_at TIMESTAMPTZ,
  resolution_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE RESTRICT,
  candidate_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT,
  is_visible BOOLEAN NOT NULL DEFAULT TRUE,
  edited_by UUID REFERENCES users(id) ON DELETE SET NULL,
  edited_at TIMESTAMPTZ,
  deleted_by UUID REFERENCES users(id) ON DELETE SET NULL,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS review_responses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  review_id UUID NOT NULL UNIQUE REFERENCES reviews(id) ON DELETE CASCADE,
  interviewer_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  content TEXT NOT NULL,
  is_visible BOOLEAN NOT NULL DEFAULT TRUE,
  edited_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS review_edit_histories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  review_id UUID REFERENCES reviews(id) ON DELETE SET NULL,
  previous_comment TEXT,
  previous_is_visible BOOLEAN,
  changed_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  change_type review_change_type NOT NULL,
  changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  reason TEXT
);

CREATE TABLE IF NOT EXISTS review_delete_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  original_review_id UUID NOT NULL,
  booking_id UUID NOT NULL,
  candidate_id UUID NOT NULL,
  interviewer_id UUID NOT NULL,
  rating INT NOT NULL,
  comment TEXT,
  deleted_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  deleted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  reason TEXT
);

CREATE TABLE IF NOT EXISTS platform_configs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  key TEXT NOT NULL UNIQUE,
  value TEXT NOT NULL,
  description TEXT,
  updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS config_audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  config_key TEXT NOT NULL,
  previous_value TEXT,
  new_value TEXT NOT NULL,
  changed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  reason TEXT
);

CREATE TABLE IF NOT EXISTS admin_action_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  action TEXT NOT NULL,
  target_type TEXT NOT NULL,
  target_id UUID,
  metadata JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type notification_type NOT NULL,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  action_url TEXT,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  read_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notification_preferences (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type notification_type NOT NULL,
  email_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, type)
);

CREATE TABLE IF NOT EXISTS email_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  to_email CITEXT NOT NULL,
  template_name TEXT NOT NULL,
  idempotency_key TEXT NOT NULL UNIQUE,
  status email_status NOT NULL DEFAULT 'PENDING',
  error_message TEXT,
  retry_count INT NOT NULL DEFAULT 0,
  sent_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS outbox_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  aggregate_type TEXT NOT NULL,
  aggregate_id UUID NOT NULL,
  event_type TEXT NOT NULL,
  payload JSONB NOT NULL,
  status job_status NOT NULL DEFAULT 'PENDING',
  retry_count INT NOT NULL DEFAULT 0,
  next_run_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  processed_at TIMESTAMPTZ,
  UNIQUE (aggregate_type, aggregate_id, event_type)
);

CREATE TABLE IF NOT EXISTS scheduled_jobs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  type TEXT NOT NULL,
  reference_type TEXT NOT NULL,
  reference_id UUID NOT NULL,
  run_at TIMESTAMPTZ NOT NULL,
  status job_status NOT NULL DEFAULT 'PENDING',
  attempts INT NOT NULL DEFAULT 0,
  last_error TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (type, reference_type, reference_id)
);

CREATE INDEX IF NOT EXISTS idx_users_created_at ON users(created_at);
CREATE INDEX IF NOT EXISTS idx_users_is_active ON users(is_active);
CREATE INDEX IF NOT EXISTS idx_user_roles_role ON user_roles(role);
CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_id ON refresh_tokens(user_id);
CREATE INDEX IF NOT EXISTS idx_interviewer_profiles_status ON interviewer_profiles(status);
CREATE INDEX IF NOT EXISTS idx_interviewer_profiles_rating ON interviewer_profiles(avg_rating DESC NULLS LAST, total_reviews DESC);
CREATE INDEX IF NOT EXISTS idx_interviewer_profiles_price ON interviewer_profiles(price_per_slot_win);
CREATE INDEX IF NOT EXISTS idx_available_slots_lookup ON available_slots(interviewer_id, start_at, status);
CREATE INDEX IF NOT EXISTS idx_available_slots_status_locked_until ON available_slots(status, locked_until);
CREATE INDEX IF NOT EXISTS idx_bookings_candidate_time ON bookings(candidate_id, start_at DESC);
CREATE INDEX IF NOT EXISTS idx_bookings_interviewer_time ON bookings(interviewer_id, start_at DESC);
CREATE INDEX IF NOT EXISTS idx_bookings_status_created_at ON bookings(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_booking_status_history_booking ON booking_status_history(booking_id, created_at);
CREATE INDEX IF NOT EXISTS idx_wallet_transactions_wallet_created ON wallet_transactions(wallet_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_transactions_reference ON wallet_transactions(reference_type, reference_id);
CREATE INDEX IF NOT EXISTS idx_topup_transactions_status_created ON topup_transactions(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_withdrawal_requests_status_created ON withdrawal_requests(status, created_at);
CREATE INDEX IF NOT EXISTS idx_commission_entries_status ON commission_entries(status, created_at);
CREATE INDEX IF NOT EXISTS idx_session_reports_status_created ON session_reports(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_reviews_interviewer_visible_created ON reviews(interviewer_id, is_visible, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_user_unread_created ON notifications(user_id, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_email_logs_status_created ON email_logs(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_admin_action_logs_target ON admin_action_logs(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_admin_action_logs_admin_created ON admin_action_logs(admin_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_outbox_events_due ON outbox_events(status, next_run_at);
CREATE INDEX IF NOT EXISTS idx_scheduled_jobs_due ON scheduled_jobs(status, run_at);

INSERT INTO platform_configs (key, value, description)
VALUES
  ('min_topup_win', '50', 'Minimum Win amount for top-up'),
  ('min_withdrawal_win', '100', 'Minimum Win amount for withdrawal'),
  ('min_price_per_session', '50', 'Minimum interviewer price per slot'),
  ('slot_advance_weeks', '4', 'Number of weeks to generate slots in advance'),
  ('slot_buffer_hours', '2', 'Hours before a slot can be shown/booked'),
  ('pending_win_settle_days', '3', 'Days before pending interviewer Win becomes available'),
  ('review_deadline_days', '30', 'Days after completion when candidate can review'),
  ('booking_lock_minutes', '10', 'Minutes to lock a slot during checkout')
ON CONFLICT (key) DO NOTHING;

INSERT INTO currency_configs (country, local_currency, local_per_win, is_active)
VALUES ('VN', 'VND', 1000, TRUE)
ON CONFLICT (country, local_currency) DO NOTHING;
