# PRD-08: Admin Panel & Platform Configuration

**Phase:** 5  
**Priority:** P0  
**Status:** Draft

---

## 1. Overview

Bảng điều khiển Admin tập trung cho phép quản lý toàn bộ hệ thống: users, interviewers, bookings, transactions, withdrawals, reviews, và các cấu hình nền tảng (commission rate, Win exchange rate, payout windows, system params).

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Admin | Tôi muốn xem dashboard tổng quan: GMV, sessions, users mới | P1 |
| US-02 | Admin | Tôi muốn quản lý toàn bộ users (search, filter, block) | P0 |
| US-03 | Admin | Tôi muốn phê duyệt/từ chối Interviewer | P0 |
| US-04 | Admin | Tôi muốn xem và tìm kiếm tất cả bookings | P1 |
| US-05 | Admin | Tôi muốn xem tất cả giao dịch TopUp và chi tiết webhook | P1 |
| US-06 | Admin | Tôi muốn xử lý lệnh rút tiền của Interviewer | P0 |
| US-07 | Admin | Tôi muốn moderate review | P0 |
| US-08 | Admin | Tôi muốn cấu hình commission rate với lịch sử thay đổi | P0 |
| US-09 | Admin | Tôi muốn cấu hình tỷ giá Win theo quốc gia | P0 |
| US-10 | Admin | Tôi muốn cấu hình cửa sổ payout (W1/W2 dates) | P0 |
| US-11 | Admin | Tôi muốn cấu hình min/max cho topup, withdrawal | P1 |
| US-12 | Admin | Tôi muốn xử lý report/dispute từ Candidate hoặc Interviewer | P0 |

---

## 3. Functional Requirements

### 3.1 Admin Dashboard

- **FR-01:** Trang chủ Admin `/admin/dashboard` hiển thị metrics:
  - Tổng GMV (Gross Merchandise Value) trong tháng / tháng trước
  - Tổng sessions hoàn thành trong tháng
  - Users mới đăng ký trong 7 ngày
  - Pending approvals count (badge)
  - Pending withdrawals count (badge)
  - Tổng hoa hồng platform trong tháng
- **FR-02:** Charts: đường biểu đồ GMV theo tuần (30 ngày gần nhất), bar chart sessions/ngày.

### 3.2 User Management

- **FR-03:** Danh sách users tại `/admin/users`:
  - Search by: tên, email, phone
  - Filter by: role, status (active/inactive), created date range
  - Paginate (20 per page)
- **FR-04:** Chi tiết user: thông tin cá nhân, roles, booking history, wallet balance, login history.
- **FR-05:** Admin có thể:
  - Thêm/xoá role cho user (trừ self)
  - Deactivate/reactivate user (không thể delete để giữ data integrity)
  - Reset và revoke tất cả sessions của user

### 3.3 Interviewer Approval (ref PRD-02)

- **FR-06:** Quick filter "Pending approval" với badge count trên sidebar.
- **FR-07:** Bulk approve: chọn nhiều Interviewer pending → approve all.

### 3.4 Booking Management

- **FR-08:** Danh sách `/admin/bookings`: filter by status, date range, candidate, interviewer.
- **FR-09:** Chi tiết booking: tất cả thông tin + timeline trạng thái + transaction link + session link.
- **FR-10:** Admin có thể force-cancel một booking (với lý do) → tự động hoàn Win cho Candidate.
- **FR-10a:** Admin có thể resolve booking `DISPUTED` bằng một trong các kết quả: refund Candidate, complete booking và credit Interviewer, cancel không refund, hoặc custom manual adjustment.
- **FR-10b:** Booking detail hiển thị evidence cho dispute/no-show: join timestamps, session duration, chat, interviewer notes, feedback, transaction links.

### 3.5 Transaction Management

- **FR-11:** Danh sách `/admin/transactions`: tất cả TopupTransactions.
- **FR-12:** Filter: gateway, status, date range, candidate.
- **FR-13:** Click vào transaction → xem raw webhook payload (JSON viewer).
- **FR-14:** Admin thủ công credit Win cho Candidate kèm lý do (manual adjustment).

### 3.6 Withdrawal Management (ref PRD-05)

- **FR-15:** Dashboard sub-section: filter theo window (W1/W2), tháng, trạng thái.
- **FR-16:** Sorted by: `createdAt ASC` (FIFO processing).
- **FR-17:** Bulk export lệnh rút PENDING dạng CSV để hỗ trợ chuyển khoản batch.
- **FR-18:** Admin mark nhiều request là PROCESSING cùng lúc, sau đó mark COMPLETED từng cái khi đã chuyển xong.

### 3.7 Review Moderation (ref PRD-07)

- **FR-19:** Review list với filter: rating ≤ X, có report, isVisible.
- **FR-20:** Quick action buttons: Hide / Edit / Delete trực tiếp từ list (không cần vào detail).

### 3.8 Dispute And Report Management

- **FR-21:** Admin xem danh sách report/dispute tại `/admin/disputes`.
- **FR-22:** Filter theo status, reporter role, booking status, date range.
- **FR-23:** Admin resolve dispute phải nhập reason bắt buộc.
- **FR-24:** Resolve action phải tạo `AdminActionLog` và các WalletTransaction/PlatformLedger adjustment nếu có.

### 3.9 Platform Configuration

- **FR-25:** Config panel tại `/admin/config` — tổ chức theo sections:

  **Commission:**
  - Xem rate hiện tại + ngày áp dụng
  - Tạo rate mới với `effectiveFrom` (có thể đặt trước)
  - Xem lịch sử thay đổi rate

  **Win Currency:**
  - Danh sách theo country
  - Cập nhật `localPerWin` cho từng country
  - Thêm country mới

  **Payout Windows:**
  - Cấu hình ngày mở W1 (default: 1) và đóng W1 (default: 15)
  - Cấu hình ngày mở W2 (default: 16) và đóng W2 (default: cuối tháng)

  **System Params:** (dạng key-value table)
  | Key | Default | Mô tả |
  |-----|---------|-------|
  | `min_topup_win` | 50 | Win tối thiểu khi nạp |
  | `min_withdrawal_win` | 100 | Win tối thiểu khi rút |
  | `min_price_per_session` | 50 | Giá tối thiểu 1 slot của Interviewer |
  | `slot_advance_weeks` | 4 | Số tuần generate slot trước |
  | `slot_buffer_hours` | 2 | Giờ buffer trước khi slot visible |
  | `pending_win_settle_days` | 3 | Số ngày để Win pending → available |
  | `review_deadline_days` | 30 | Số ngày Candidate còn có thể review sau session |
  | `booking_lock_minutes` | 10 | Số phút lock slot khi đang thanh toán |

- **FR-26:** Tất cả thay đổi config lưu audit log: ai thay đổi, thay đổi gì, khi nào (trước/sau).
- **FR-27:** Config thay đổi phải qua **confirmation dialog** với hiển thị rõ old value → new value.

---

## 4. Non-Functional Requirements

- **NFR-01:** Admin panel chỉ accessible với role ADMIN (middleware guard).
- **NFR-02:** Tất cả hành động write (approve, reject, config change, manual credit) phải có audit log.
- **NFR-03:** Dashboard metrics được cache 5 phút (Redis), không query realtime.
- **NFR-04:** CSV export chạy async (background job), gửi link download qua email hoặc in-app notification.

---

## 5. API Endpoints

```
GET    /admin/dashboard/metrics              → summary metrics
GET    /admin/dashboard/charts               → chart data (query: period)

GET    /admin/users                          → list + filter
GET    /admin/users/:id                      → detail
PATCH  /admin/users/:id                      → update roles, status
POST   /admin/users/:id/deactivate           → deactivate
POST   /admin/users/:id/reactivate           → reactivate
POST   /admin/users/:id/revoke-sessions      → revoke all sessions

GET    /admin/bookings                       → list + filter
GET    /admin/bookings/:id                   → detail
POST   /admin/bookings/:id/force-cancel      → force cancel
POST   /admin/bookings/:id/resolve-dispute   → resolve disputed booking

GET    /admin/transactions/topup             → list + filter
GET    /admin/transactions/topup/:id         → detail + raw payload
POST   /admin/candidate/:id/credit-win       → manual credit

GET    /admin/withdrawals                    → list + filter
PATCH  /admin/withdrawals/:id/status         → PROCESSING / COMPLETED / REJECTED
GET    /admin/withdrawals/export             → CSV export (async)

GET    /admin/disputes                       → list reports/disputes
GET    /admin/disputes/:id                   → dispute detail + evidence
POST   /admin/disputes/:id/resolve           → resolve dispute

GET    /admin/config                         → all config values
PATCH  /admin/config/commission              → update commission
PATCH  /admin/config/currency/:country       → update currency config
PATCH  /admin/config/payout-windows          → update W1/W2 dates
PATCH  /admin/config/params/:key             → update system param
GET    /admin/config/audit-log               → config change history
```

---

## 6. Data Model

```prisma
PlatformConfig {
  id
  key: String @unique
  value: String
  description: String?
  updatedBy: String
  updatedAt: DateTime
}

ConfigAuditLog {
  id
  configKey: String
  previousValue: String?
  newValue: String
  changedBy: String      // admin userId
  changedAt: DateTime
  reason: String?
}

AdminActionLog {
  id
  adminId: String
  action: String         // "APPROVE_INTERVIEWER", "FORCE_CANCEL_BOOKING", ...
  targetType: String     // "User", "Booking", "Review", ...
  targetId: String
  metadata: Json?        // additional context
  createdAt: DateTime
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Admin không thể deactivate chính mình |
| BR-02 | Admin không thể remove ADMIN role khỏi chính mình |
| BR-03 | Config thay đổi phải có confirmation và được log |
| BR-04 | Force cancel booking → hoàn Win bất kể thời gian (override BR-06 của PRD-03) |
| BR-05 | Manual credit phải có lý do (bắt buộc) và được log trong AdminActionLog |
| BR-06 | Commission rate mới với `effectiveFrom` trong quá khứ không được phép |
| BR-07 | Payout window dates không được overlap (W1.end < W2.start) |
| BR-08 | Resolve dispute phải có reason, audit log và money adjustment atomic nếu có |

---

## 8. UI/UX Requirements

- Sidebar: nhóm menu theo domain (Users, Content, Finance, Config).
- Badge đỏ trên sidebar items khi có pending actions (approvals, withdrawals).
- Config panel: grouping rõ ràng, mỗi field có description tooltip.
- Audit log: timeline view, searchable by admin name và config key.
- Dispute detail: timeline + evidence + clear resolve actions.
- CSV export: toast "Đang xử lý... bạn sẽ nhận được email khi xong".
- Dark mode support cho admin panel (tách với frontend).

---

## 9. Acceptance Criteria

- [ ] Non-admin URL `/admin/*` trả về 403
- [ ] Admin approve interviewer → interviewer xuất hiện trên public listing ngay lập tức
- [ ] Admin thay đổi commission rate → audit log ghi nhận old/new value và admin identity
- [ ] Admin force-cancel booking → Win hoàn về Candidate bất kể thời gian
- [ ] Admin manual credit → WalletTransaction tạo với type MANUAL_CREDIT và note
- [ ] Export CSV withdrawal → nhận link download qua email trong 2 phút
- [ ] Dashboard metrics load < 500ms (from cache)
- [ ] Config thay đổi không áp dụng retroactively cho data cũ
- [ ] Admin resolve dispute → booking/wallet/ledger cập nhật atomic và có audit log
