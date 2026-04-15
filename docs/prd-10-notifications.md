# PRD-10: Notification System

**Phase:** 2 (email) → 4 (in-app)  
**Priority:** P1  
**Status:** Draft

---

## 1. Overview

Hệ thống thông báo đa kênh: Email (transactional) và In-app notification (real-time + persistent). Tất cả thông báo được cấu hình theo template, hỗ trợ đa ngôn ngữ, và có lịch sử để user xem lại.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Candidate | Tôi muốn nhận email khi booking được xác nhận | P0 |
| US-02 | Interviewer | Tôi muốn nhận email khi có booking mới | P0 |
| US-03 | Both | Tôi muốn nhận reminder 24h và 1h trước session | P1 |
| US-04 | Candidate | Tôi muốn nhận thông báo khi feedback đã sẵn sàng | P0 |
| US-05 | Interviewer | Tôi muốn nhận thông báo khi transcript đã xử lý xong | P0 |
| US-06 | Interviewer | Tôi muốn nhận thông báo khi lệnh rút tiền được xử lý | P0 |
| US-07 | Both | Tôi muốn xem notification bell với count chưa đọc | P1 |
| US-08 | Both | Tôi muốn đánh dấu tất cả thông báo là đã đọc | P1 |
| US-09 | Admin | Tôi muốn nhận email khi có Interviewer đăng ký mới | P1 |
| US-10 | Both | Tôi muốn nhận thông báo khi có yêu cầu đổi lịch hoặc dispute được xử lý | P1 |

---

## 3. Functional Requirements

### 3.1 Email Notifications

Danh sách events và template email:

| Event | Trigger | Người nhận | Template |
|-------|---------|-----------|---------|
| Booking Confirmed | Booking → CONFIRMED | Candidate + Interviewer | `booking-confirmed` |
| Booking Cancelled | Booking → CANCELLED/REFUNDED | Candidate + Interviewer | `booking-cancelled` |
| Reminder 24h | Cron: 24h trước session | Candidate + Interviewer | `session-reminder-24h` |
| Reminder 1h | Cron: 1h trước session | Candidate + Interviewer | `session-reminder-1h` |
| Feedback Ready | Interviewer submit feedback | Candidate | `feedback-ready` |
| Transcript Ready | STT hoàn tất | Interviewer | `transcript-ready` |
| Withdrawal Approved | Admin approve | Interviewer | `withdrawal-approved` |
| Withdrawal Rejected | Admin reject | Interviewer | `withdrawal-rejected` |
| TopUp Success | Webhook verified | Candidate | `topup-success` |
| Interviewer Approved | Admin approve | Interviewer | `interviewer-approved` |
| Interviewer Rejected | Admin reject | Interviewer | `interviewer-rejected` |
| New Interviewer (Admin) | Interviewer submit | Admin | `admin-new-interviewer` |
| Reschedule Requested | Reschedule request created | Other booking participant | `reschedule-requested` |
| Reschedule Resolved | Reschedule accepted/rejected | Candidate + Interviewer | `reschedule-resolved` |
| No-Show Recorded | Booking → NO_SHOW | Candidate + Interviewer + Admin | `booking-no-show` |
| Dispute Resolved | Admin resolve dispute | Candidate + Interviewer | `dispute-resolved` |

- **FR-01:** Tất cả email gửi qua **Resend.dev** API.
- **FR-02:** Template email dùng React Email hoặc Handlebars, có phiên bản theo locale.
- **FR-03:** Email gồm: Logo, nội dung chính, CTA button, footer với unsubscribe link.
- **FR-04:** Retry tự động 3 lần nếu gửi thất bại (exponential backoff: 1s, 5s, 30s).
- **FR-05:** Log kết quả gửi email vào `EmailLog` (success/failed + error message).

### 3.2 In-App Notification

- **FR-06:** Notification bell icon trên navbar hiển thị count unread (badge đỏ).
- **FR-07:** Click bell → dropdown hiển thị 10 thông báo gần nhất, có "Xem tất cả" dẫn đến `/notifications`.
- **FR-08:** Mỗi notification có: icon (theo type), title, description, timestamp, trạng thái read/unread, link action.
- **FR-09:** Real-time notification qua Socket.IO (emit event `notification` khi có thông báo mới).
- **FR-10:** Notification tự động đánh dấu đã đọc khi user click vào.
- **FR-11:** Nút "Đánh dấu tất cả đã đọc" trên trang `/notifications`.
- **FR-12:** Giữ lại tối đa 90 ngày notification history per user. Cũ hơn → auto delete (cron job).

### 3.3 Notification Types (In-App)

| Type | Icon | Title | Link |
|------|------|-------|------|
| BOOKING_CONFIRMED | 📅 | Đặt lịch thành công | /candidate/bookings/:id |
| BOOKING_CANCELLED | ❌ | Lịch hẹn đã bị huỷ | /candidate/bookings/:id |
| SESSION_REMINDER | ⏰ | Nhắc nhở: còn X giờ | /room/:roomId |
| FEEDBACK_READY | 📝 | Feedback đã sẵn sàng | /candidate/sessions/:id |
| TRANSCRIPT_READY | 🎙️ | Transcript đã xử lý xong | /interviewer/sessions/:id/feedback |
| WITHDRAWAL_PROCESSED | 💰 | Lệnh rút tiền: [status] | /interviewer/wallet |
| PAYMENT_SUCCESS | 💳 | Nạp tiền thành công | /candidate/wallet |
| APPROVAL_RESULT | ✅ | Đơn đăng ký đã được xét duyệt | /interviewer/onboarding/status |
| RESCHEDULE_UPDATE | 📆 | Cập nhật đổi lịch | /candidate/bookings/:id hoặc /interviewer/bookings/:id |
| DISPUTE_UPDATE | ⚠️ | Cập nhật khiếu nại | /candidate/bookings/:id hoặc /interviewer/bookings/:id |

### 3.4 Preferences

- **FR-13:** User có thể tắt/bật từng loại email notification trong `/settings/notifications`.
- **FR-14:** In-app notification không thể tắt (luôn bật).
- **FR-15:** Preference lưu theo user, được apply trước khi gửi email.

---

## 4. Non-Functional Requirements

- **NFR-01:** Email gửi async qua queue (BullMQ + Redis), không block request flow.
- **NFR-02:** Thời gian gửi email: < 30 giây sau trigger event.
- **NFR-03:** In-app notification real-time: deliver trong < 2 giây.
- **NFR-04:** Không gửi duplicate email cho cùng 1 event (idempotency key per job).

---

## 5. API Endpoints

```
GET    /notifications                    → danh sách notifications (paginated)
PATCH  /notifications/read-all           → đánh dấu tất cả đã đọc
PATCH  /notifications/:id/read           → đánh dấu 1 thông báo đã đọc
GET    /notifications/unread-count       → số lượng chưa đọc (cho badge)

GET    /settings/notifications           → email preferences
PATCH  /settings/notifications           → update preferences

Admin:
GET    /admin/email-logs                 → lịch sử gửi email (filter by status, type)
POST   /admin/email-logs/:id/retry       → retry gửi email thất bại
```

Socket.IO Events:
```
notification:new    → Server emit khi có notification mới
notification:count  → Server emit cập nhật unread count
```

---

## 6. Data Model

```prisma
Notification {
  id, userId
  type: NotificationType
  title: String
  description: String
  actionUrl: String?
  isRead: Boolean @default(false)
  readAt: DateTime?
  createdAt: DateTime
}

enum NotificationType {
  BOOKING_CONFIRMED BOOKING_CANCELLED SESSION_REMINDER
  FEEDBACK_READY TRANSCRIPT_READY WITHDRAWAL_PROCESSED
  PAYMENT_SUCCESS APPROVAL_RESULT
  RESCHEDULE_UPDATE DISPUTE_UPDATE
}

EmailLog {
  id, userId
  toEmail: String
  templateName: String
  status: EmailStatus
  errorMessage: String?
  retryCount: Int @default(0)
  sentAt: DateTime?
  createdAt: DateTime
}

enum EmailStatus { PENDING SENT FAILED }

NotificationPreference {
  id, userId
  type: NotificationType
  emailEnabled: Boolean @default(true)
  updatedAt: DateTime
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Email gửi qua queue, không gửi trực tiếp từ business logic |
| BR-02 | Nếu user tắt email type → không enqueue job gửi email |
| BR-03 | In-app notification luôn được tạo, kể cả khi user tắt email |
| BR-04 | Reminder jobs được schedule khi Booking → CONFIRMED, cancel nếu booking bị huỷ |
| BR-05 | Email retry tối đa 3 lần, sau đó đánh dấu FAILED và alert Admin |
| BR-06 | Notification history xoá sau 90 ngày (cron job hàng ngày) |
| BR-07 | Reschedule accept → cancel reminder cũ và schedule reminder mới theo slot mới |

---

## 8. Acceptance Criteria

- [ ] Booking CONFIRMED → cả Candidate và Interviewer nhận email trong < 30 giây
- [ ] Email reminder tự động gửi đúng 24h và 1h trước session
- [ ] Huỷ booking → reminder jobs bị cancel, không gửi nhầm
- [ ] Notification bell hiển thị đúng count unread, cập nhật real-time
- [ ] User tắt email loại SESSION_REMINDER → không nhận email reminder (vẫn nhận in-app)
- [ ] Email gửi thất bại → retry 3 lần, Admin thấy trong email-log dashboard
- [ ] Gửi 2 lần cùng event → chỉ 1 email (idempotency)
- [ ] Reschedule accepted → reminder cũ bị huỷ, reminder mới được tạo
- [ ] Dispute resolved → Candidate và Interviewer nhận notification với action link đúng role
