# Database Structure

Tài liệu này tóm tắt cấu trúc trong `database-schema.postgres.sql` theo domain để dễ review trước khi triển khai migration chính thức.

## 1. Tổng Quan Domain

| Domain | Bảng chính | Vai trò |
|---|---|---|
| Core/Auth | `users`, `user_roles`, `refresh_tokens`, `uploaded_files` | Tài khoản, phân quyền, phiên đăng nhập, file private |
| Interviewer | `interviewer_profiles`, `interviewer_profile_versions` | Hồ sơ interviewer, approval, version lịch sử submit |
| Availability & Booking | `availability_templates`, `availability_exceptions`, `available_slots`, `bookings`, `booking_slots`, `booking_status_history`, `reschedule_requests` | Lịch rảnh, slot cụ thể, booking lifecycle, đổi lịch |
| Wallet & Payment | `wallets`, `wallet_transactions`, `currency_configs`, `topup_transactions`, `payment_webhook_events` | Ví Win, ledger giao dịch, top-up, webhook idempotency |
| Commission & Withdrawal | `commission_configs`, `commission_entries`, `platform_ledger_entries`, `saved_bank_accounts`, `withdrawal_requests` | Hoa hồng, doanh thu platform, rút tiền interviewer |
| Session | `interview_sessions`, `session_join_events`, `session_feedbacks`, `recording_chunks`, `session_reports` | Phòng WebRTC, join evidence, feedback, recording, dispute |
| Review | `reviews`, `review_responses`, `review_edit_histories`, `review_delete_logs` | Review candidate, phản hồi interviewer, moderation audit |
| Admin & Config | `platform_configs`, `config_audit_logs`, `admin_action_logs` | Cấu hình hệ thống, audit config/admin action |
| Notification & Async | `notifications`, `notification_preferences`, `email_logs`, `outbox_events`, `scheduled_jobs` | In-app notification, email log, outbox event, scheduled jobs |

## 2. Core/Auth

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `users` | `id` | - | `email UNIQUE`, `created_at`, `is_active` | User dùng chung cho Candidate, Interviewer, Admin |
| `user_roles` | `(user_id, role)` | `user_id -> users.id` | `role` | Một user có nhiều role |
| `refresh_tokens` | `id` | `user_id -> users.id` | `token_hash UNIQUE`, `user_id` | Refresh token rotation/revoke |
| `uploaded_files` | `id` | `owner_id -> users.id` | `storage_key UNIQUE` | CV, resume, JD, recording-related private files |

## 3. Interviewer

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `interviewer_profiles` | `id` | `user_id -> users.id`, `cv_file_id -> uploaded_files.id`, `approved_by/suspended_by -> users.id` | `user_id UNIQUE`, `status`, `(avg_rating, total_reviews)`, `price_per_slot_win` | Hồ sơ hiện tại của interviewer |
| `interviewer_profile_versions` | `id` | `interviewer_profile_id -> interviewer_profiles.id`, `reviewed_by -> users.id` | `(interviewer_profile_id, version) UNIQUE` | Lưu lịch sử mỗi lần submit/resubmit |

## 4. Availability & Booking

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `availability_templates` | `id` | `interviewer_id -> users.id` | `(interviewer_id, day_of_week, start_hour, start_minute) UNIQUE` | Template lịch recurring hằng tuần |
| `availability_exceptions` | `id` | `interviewer_id -> users.id` | `(interviewer_id, blocked_date) UNIQUE` | Ngày block cụ thể |
| `available_slots` | `id` | `interviewer_id -> users.id`, `locked_by_user_id -> users.id`, `source_template_id -> availability_templates.id` | `(interviewer_id, start_at) UNIQUE`, `(interviewer_id, start_at, status)`, `(status, locked_until)` | Slot cụ thể, source of truth chống double booking |
| `bookings` | `id` | `candidate_id/interviewer_id/cancelled_by -> users.id`, `resume_file_id/jd_file_id -> uploaded_files.id` | `meeting_room_id UNIQUE`, `(candidate_id, start_at)`, `(interviewer_id, start_at)`, `(status, created_at)` | Booking lifecycle chính |
| `booking_slots` | `(booking_id, slot_id)` | `booking_id -> bookings.id`, `slot_id -> available_slots.id` | `slot_id UNIQUE` | Hỗ trợ booking nhiều slot liên tiếp |
| `booking_status_history` | `id` | `booking_id -> bookings.id`, `changed_by_user_id -> users.id` | `(booking_id, created_at)` | Timeline trạng thái booking |
| `reschedule_requests` | `id` | `booking_id -> bookings.id`, `proposed_by/responded_by -> users.id`, `new_slot_id -> available_slots.id` | partial unique `booking_id WHERE status='PENDING'` | Chỉ 1 request pending mỗi booking |

## 5. Wallet, Payment, Commission

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `wallets` | `id` | `owner_id -> users.id` | `(owner_id, owner_type) UNIQUE` | Ví dùng chung cho Candidate/Interviewer/Platform |
| `wallet_transactions` | `id` | `wallet_id -> wallets.id` | `idempotency_key UNIQUE`, `(wallet_id, created_at)`, `(reference_type, reference_id)` | Ledger bắt buộc cho mọi thay đổi Win |
| `currency_configs` | `id` | `updated_by -> users.id` | `(country, local_currency) UNIQUE` | Tỷ giá Win theo quốc gia |
| `topup_transactions` | `id` | `candidate_id -> users.id`, `wallet_id -> wallets.id` | `gateway_order_id UNIQUE`, `gateway_transaction_id UNIQUE`, `idempotency_key UNIQUE`, `(status, created_at)` | Giao dịch nạp Win qua gateway |
| `payment_webhook_events` | `id` | - | `(gateway, event_id) UNIQUE` | Log webhook raw, chống xử lý trùng |
| `commission_configs` | `id` | `created_by -> users.id` | - | Cấu hình commission theo `effective_from` |
| `commission_entries` | `id` | `booking_id -> bookings.id`, `interviewer_id -> users.id` | `booking_id UNIQUE`, `(status, created_at)` | Commission idempotent theo booking |
| `platform_ledger_entries` | `id` | `booking_id -> bookings.id`, `commission_entry_id -> commission_entries.id` | `booking_id UNIQUE` | Ghi nhận platform fee |
| `saved_bank_accounts` | `id` | `interviewer_id -> users.id` | - | Tài khoản ngân hàng lưu sẵn |
| `withdrawal_requests` | `id` | `interviewer_id -> users.id`, `wallet_id -> wallets.id`, `processed_by -> users.id` | partial unique `interviewer_id WHERE status IN ('PENDING','PROCESSING')`, `(status, created_at)` | Lệnh rút tiền, chỉ 1 active request/interviewer |

## 6. Session

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `interview_sessions` | `id` | `booking_id -> bookings.id` | `booking_id UNIQUE`, `room_id UNIQUE` | Session WebRTC 1-1 với booking |
| `session_join_events` | `id` | `session_id -> interview_sessions.id`, `user_id -> users.id` | - | Evidence join/leave cho no-show/dispute |
| `session_feedbacks` | `id` | `session_id -> interview_sessions.id` | `session_id UNIQUE` | Feedback interviewer sau session |
| `recording_chunks` | `id` | `session_id -> interview_sessions.id` | `storage_key UNIQUE`, `(session_id, chunk_index) UNIQUE` | Chunk upload recording |
| `session_reports` | `id` | `session_id -> interview_sessions.id`, `booking_id -> bookings.id`, `reporter_id/resolved_by -> users.id` | `(status, created_at)` | Report/dispute liên quan session/booking |

## 7. Review

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `reviews` | `id` | `booking_id -> bookings.id`, `candidate_id/interviewer_id/edited_by/deleted_by -> users.id` | `booking_id UNIQUE`, `(interviewer_id, is_visible, created_at)` | 1 review cho mỗi booking, soft delete |
| `review_responses` | `id` | `review_id -> reviews.id`, `interviewer_id -> users.id` | `review_id UNIQUE` | Interviewer response 1 lần/review |
| `review_edit_histories` | `id` | `review_id -> reviews.id`, `changed_by -> users.id` | - | Audit edit/hide/unhide/delete |
| `review_delete_logs` | `id` | `deleted_by -> users.id` | - | Snapshot khi cần hard delete |

## 8. Admin, Notification, Async

| Bảng | Primary Key | Foreign Key chính | Unique/Index quan trọng | Ghi chú |
|---|---|---|---|---|
| `platform_configs` | `id` | `updated_by -> users.id` | `key UNIQUE` | Config key-value |
| `config_audit_logs` | `id` | `changed_by -> users.id` | - | Audit thay đổi config |
| `admin_action_logs` | `id` | `admin_id -> users.id` | `(target_type, target_id)`, `(admin_id, created_at)` | Audit mọi admin write action |
| `notifications` | `id` | `user_id -> users.id` | `(user_id, is_read, created_at)` | In-app notification |
| `notification_preferences` | `id` | `user_id -> users.id` | `(user_id, type) UNIQUE` | Email preference theo notification type |
| `email_logs` | `id` | `user_id -> users.id` | `idempotency_key UNIQUE`, `(status, created_at)` | Email delivery log/retry |
| `outbox_events` | `id` | - | `(aggregate_type, aggregate_id, event_type) UNIQUE`, `(status, next_run_at)` | Transactional outbox cho event async |
| `scheduled_jobs` | `id` | - | `(type, reference_type, reference_id) UNIQUE`, `(status, run_at)` | Reminder, settle pending Win, retention jobs |

## 9. ERD Rút Gọn

```mermaid
erDiagram
  users ||--o{ user_roles : has
  users ||--o{ refresh_tokens : owns
  users ||--o{ uploaded_files : uploads
  users ||--o| interviewer_profiles : may_have
  interviewer_profiles ||--o{ interviewer_profile_versions : versions

  users ||--o{ availability_templates : interviewer
  users ||--o{ availability_exceptions : interviewer
  users ||--o{ available_slots : interviewer
  availability_templates ||--o{ available_slots : generates
  users ||--o{ bookings : candidate
  users ||--o{ bookings : interviewer
  bookings ||--o{ booking_slots : contains
  available_slots ||--o| booking_slots : booked_by
  bookings ||--o{ booking_status_history : status_timeline
  bookings ||--o{ reschedule_requests : has
  available_slots ||--o{ reschedule_requests : proposed_slot

  users ||--o{ wallets : owns
  wallets ||--o{ wallet_transactions : ledger
  users ||--o{ topup_transactions : candidate
  wallets ||--o{ topup_transactions : receives
  bookings ||--o| commission_entries : creates
  commission_entries ||--o| platform_ledger_entries : platform_fee
  wallets ||--o{ withdrawal_requests : withdraws

  bookings ||--o| interview_sessions : has
  interview_sessions ||--o{ session_join_events : join_events
  interview_sessions ||--o| session_feedbacks : feedback
  interview_sessions ||--o{ recording_chunks : chunks
  bookings ||--o{ session_reports : reports

  bookings ||--o| reviews : reviewed_by_candidate
  reviews ||--o| review_responses : interviewer_response
  reviews ||--o{ review_edit_histories : audit

  users ||--o{ notifications : receives
  users ||--o{ notification_preferences : configures
  users ||--o{ email_logs : email_history
```

## 10. Luồng Dữ Liệu Quan Trọng

| Luồng | Bảng liên quan | Ghi chú scale/atomic |
|---|---|---|
| Candidate book slot | `available_slots`, `bookings`, `booking_slots`, `wallets`, `wallet_transactions`, `booking_status_history`, `outbox_events` | Cần DB transaction + unique slot để chống double-booking |
| Top-up PayOS | `topup_transactions`, `payment_webhook_events`, `wallets`, `wallet_transactions`, `email_logs/outbox_events` | Webhook phải idempotent bằng `gateway_order_id`, `gateway_transaction_id`, `event_id` |
| Booking completed | `bookings`, `booking_status_history`, `commission_entries`, `platform_ledger_entries`, `wallets`, `wallet_transactions` | `commission_entries.booking_id UNIQUE` chống credit 2 lần |
| Reschedule accepted | `reschedule_requests`, `available_slots`, `booking_slots`, `bookings`, `scheduled_jobs`, `outbox_events` | Cancel reminder cũ, schedule reminder mới |
| Withdrawal | `withdrawal_requests`, `wallets`, `wallet_transactions`, `admin_action_logs` | Partial unique bảo đảm 1 active request/interviewer |
| Dispute resolve | `session_reports`, `bookings`, `wallets`, `wallet_transactions`, `platform_ledger_entries`, `admin_action_logs` | Money adjustment phải nằm trong cùng transaction |
| Notification/email | `outbox_events`, `notifications`, `email_logs`, `scheduled_jobs` | Business transaction không gửi email trực tiếp |
