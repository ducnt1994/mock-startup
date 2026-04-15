# PRD-05: Interviewer Wallet, Commission & Withdrawal

**Phase:** 3  
**Priority:** P0  
**Status:** Draft

---

## 1. Overview

Sau khi buổi phỏng vấn hoàn tất, nền tảng tự động phân phối Win từ Candidate: trừ % hoa hồng (platform fee) và chuyển phần còn lại vào ví của Interviewer. Interviewer tạo lệnh rút tiền 2 lần/tháng. Admin xử lý và chuyển khoản ngoài hệ thống.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Interviewer | Tôi muốn xem ví Win của mình (available, pending) | P0 |
| US-02 | Interviewer | Tôi muốn xem lịch sử thu nhập từng buổi phỏng vấn | P0 |
| US-03 | Interviewer | Tôi muốn tạo lệnh rút tiền trong cửa sổ cho phép | P0 |
| US-04 | Interviewer | Tôi muốn xem trạng thái lệnh rút tiền của mình | P0 |
| US-05 | Admin | Tôi muốn xem tất cả lệnh rút tiền đang pending | P0 |
| US-06 | Admin | Tôi muốn approve/reject lệnh rút kèm ghi chú | P0 |
| US-07 | Admin | Tôi muốn cấu hình % hoa hồng của platform | P0 |
| US-08 | Admin | Tôi muốn xem báo cáo thu nhập platform (tổng commission) | P1 |

---

## 3. Functional Requirements

### 3.1 Commission Engine

- **FR-01:** Khi Booking → `COMPLETED`, hệ thống tự động tính và phân phối Win:
  ```
  amountWin = booking.amountWin (số Win Candidate đã trả khi book)
  commissionRate = CommissionConfig.rate (active rate tại thời điểm session kết thúc)
  platformFee = floor(amountWin × commissionRate)
  interviewerEarning = amountWin - platformFee
  ```
- **FR-02:** Tạo 2 `WalletTransaction`:
  - Interviewer wallet: type `BOOKING_CREDIT`, amount = `interviewerEarning` → vào `pendingWin`
  - `PlatformLedgerEntry`: ghi nhận `platformFee` (không phải ví thật, chỉ ghi nhận doanh thu)
- **FR-03:** Win vào `pendingWin` của Interviewer (chưa rút được). Chuyển sang `availableWin` sau **3 ngày** (buffer dispute period).
- **FR-04:** Nếu Booking bị huỷ, `NO_SHOW` do Interviewer, hoặc dispute được Admin xử lý refund sau khi đã credit → tự động debit lại `pendingWin` của Interviewer và hoàn Win vào ví Candidate.
- **FR-04a:** Booking ở trạng thái `DISPUTED` không được chạy commission engine cho tới khi Admin resolve.

### 3.2 Commission Configuration

- **FR-05:** Admin cấu hình commission rate tại `/admin/config/commission`.
- **FR-06:** Rate mới tạo record `CommissionConfig` mới với `effectiveFrom` = thời điểm áp dụng.
- **FR-07:** Booking sử dụng commission rate **active tại thời điểm session COMPLETED** (không phải lúc booking).
- **FR-08:** Lịch sử thay đổi commission được lưu đầy đủ (audit trail).

### 3.3 Interviewer Wallet

- **FR-09:** Trang `/interviewer/wallet` hiển thị:
  - `availableWin`: có thể rút ngay
  - `pendingWin`: đang chờ settle (kèm breakdown từng booking)
  - Quy đổi VND tương ứng cho từng loại
  - Lịch sử giao dịch (filter by type: BOOKING_CREDIT | WITHDRAWAL | REFUND)
- **FR-10:** Mỗi dòng giao dịch liên quan booking → clickable, dẫn đến trang chi tiết booking.

### 3.4 Withdrawal Request

- **FR-11:** Cửa sổ rút tiền 2 lần/tháng:
  - **Window 1 (W1):** 1–15 tháng
  - **Window 2 (W2):** 16–cuối tháng
  - Ngoài cửa sổ → nút rút tiền bị disabled kèm thông báo "Cửa sổ rút tiền mở vào [ngày mở tiếp theo]"
- **FR-12:** Khi mở cửa sổ, Interviewer tạo `WithdrawalRequest`:
  - Nhập số Win muốn rút (tối thiểu = config `min_withdrawal_win`, tối đa = `availableWin`)
  - Nhập thông tin ngân hàng: Tên ngân hàng, Số tài khoản, Tên chủ tài khoản
  - Có thể lưu thông tin ngân hàng để dùng lại
- **FR-13:** Ngay khi tạo request:
  - `availableWin` giảm đi số Win yêu cầu rút
  - `pendingWin` tăng lên (Win đang chờ payout)
  - `WithdrawalRequest.status` = `PENDING`
- **FR-14:** Interviewer chỉ có thể có **1 request đang PENDING hoặc PROCESSING** tại một thời điểm.
- **FR-15:** Interviewer có thể huỷ request đang PENDING (trước khi Admin xử lý) → Win unlock về `availableWin`.

### 3.5 Admin Processing

- **FR-16:** Admin xem tất cả pending requests tại `/admin/withdrawals`.
- **FR-17:** Mỗi request hiển thị: Tên Interviewer, số Win, số VND quy đổi, thông tin ngân hàng, ngày tạo.
- **FR-18:** Admin **approve** (đã chuyển khoản ngoài hệ thống):
  - Status → `COMPLETED`
  - `pendingWin` của Interviewer giảm (Win đã xuất)
  - Tạo `WalletTransaction` type `WITHDRAWAL`
  - Email thông báo cho Interviewer
- **FR-19:** Admin **reject** (phải nhập lý do):
  - Status → `REJECTED`
  - Win được unlock về `availableWin` của Interviewer
  - Email thông báo kèm lý do cho Interviewer
- **FR-20:** Admin có thể filter: Window (W1/W2), Month, Status, Interviewer.

### 3.6 Manual Money Operations

- **FR-21:** Admin có thể manual credit Win cho Candidate như fallback MVP trước khi PayOS production-ready.
- **FR-22:** Mọi thao tác manual credit/debit/refund phải có reason bắt buộc và lưu `AdminActionLog`.
- **FR-23:** Refund do lỗi kỹ thuật, Interviewer no-show hoặc Admin force-cancel luôn hoàn 100% Win cho Candidate.

---

## 4. Non-Functional Requirements

- **NFR-01:** Commission tính toán phải wrap trong DB transaction (atomic với việc tạo WalletTransaction).
- **NFR-02:** Tất cả thay đổi số dư Win phải có audit trail (WalletTransaction).
- **NFR-03:** Không thể rút nhiều hơn `availableWin` — kiểm tra và lock atomic trong DB.
- **NFR-04:** Chuyển Win từ `pending → available` chạy qua cron job hàng giờ.

---

## 5. API Endpoints

Interviewer:
```
GET  /interviewer/wallet                         → số dư + summary
GET  /interviewer/wallet/transactions            → lịch sử (paginated)
POST /interviewer/wallet/withdraw               → tạo lệnh rút
GET  /interviewer/wallet/withdrawals             → danh sách lệnh rút của mình
DELETE /interviewer/wallet/withdrawals/:id       → huỷ lệnh rút (PENDING only)
GET  /interviewer/wallet/bank-accounts           → danh sách bank accounts đã lưu
POST /interviewer/wallet/bank-accounts           → thêm bank account
```

Admin:
```
GET   /admin/withdrawals                         → tất cả lệnh rút (filter, paginate)
GET   /admin/withdrawals/:id                     → chi tiết
POST  /admin/withdrawals/:id/approve             → duyệt
POST  /admin/withdrawals/:id/reject              → từ chối (body: { reason })
GET   /admin/config/commission                   → lấy commission config
POST  /admin/config/commission                   → tạo commission config mới (có effectiveFrom)
GET   /admin/reports/commission                  → tổng commission theo tháng
```

---

## 6. Data Model

```prisma
InterviewerWallet {
  id, userId
  availableWin: Int @default(0)   // có thể rút
  pendingWin: Int @default(0)     // đang chờ settle / đang chờ payout
}

CommissionConfig {
  id
  rate: Float                     // 0.0 - 1.0 (VD: 0.20)
  description: String?
  effectiveFrom: DateTime
  isActive: Boolean @default(true)
  createdBy: String
  createdAt: DateTime
}

PlatformLedgerEntry {
  id
  bookingId: String
  amountWin: Int
  commissionRateSnapshot: Float
  type: String                  // COMMISSION
  createdAt: DateTime
}

SavedBankAccount {
  id, interviewerId
  bankName: String
  accountNumber: String
  accountName: String
  isDefault: Boolean @default(false)
}

WithdrawalRequest {
  id, interviewerId
  amountWin: Int
  amountLocal: Int                // quy đổi tại thời điểm tạo request
  exchangeRateSnapshot: Int
  bankInfo: Json                  // snapshot thông tin ngân hàng
  status: WithdrawalStatus
  window: String                  // "2026-03-W1"
  processedBy: String?
  processedAt: DateTime?
  rejectionReason: String?
  createdAt: DateTime
}

enum WithdrawalStatus { PENDING PROCESSING COMPLETED REJECTED CANCELLED }
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Commission sử dụng rate active tại thời điểm Booking → COMPLETED |
| BR-02 | Win chuyển từ pending → available sau 3 ngày (buffer period) |
| BR-03 | Minimum withdrawal = config `min_withdrawal_win` (VD: 100 Win = 100,000 VND) |
| BR-04 | Chỉ 1 request PENDING/PROCESSING tại một thời điểm per Interviewer |
| BR-05 | Rút tiền chỉ được trong cửa sổ W1 (ngày 1–15) hoặc W2 (16–cuối tháng) |
| BR-06 | Ngày mở/đóng cửa sổ là configurable trong PlatformConfig |
| BR-07 | Request bị REJECTED → Win unlock về available ngay lập tức |
| BR-08 | Request đang PROCESSING → Interviewer không thể huỷ, chỉ Admin xử lý |
| BR-09 | Nếu Booking refund sau khi đã credit cho Interviewer → debit lại từ pending trước, nếu không đủ thì debit từ available |
| BR-10 | Booking DISPUTED không được credit commission cho đến khi Admin resolve |
| BR-11 | Manual money operation phải có reason và audit log |
| BR-12 | Interviewer no-show hoặc lỗi kỹ thuật được Admin xác nhận → Candidate refund 100% |

---

## 8. UI/UX Requirements

- Wallet page: 2 số dư lớn (Available / Pending) với màu phân biệt (xanh lá / vàng).
- Earnings breakdown theo session: gross Win, commission, net earning, ngày pending chuyển available.
- Countdown timer đến cửa sổ rút tiền tiếp theo (nếu đang ngoài cửa sổ).
- Form withdrawal: calculator live (nhập Win → hiển thị VND nhận được).
- Admin withdrawal list: highlight request cũ > 2 ngày chưa xử lý.
- Badge commission rate hiện tại trên admin config page.

---

## 9. Acceptance Criteria

- [ ] Booking COMPLETED → Interviewer nhận Win vào pending, platform ghi nhận commission
- [ ] Sau 3 ngày → Win tự động chuyển từ pending → available
- [ ] Ngoài cửa sổ W1/W2 → nút rút tiền bị disabled, hiện countdown
- [ ] Trong cửa sổ → tạo withdrawal → availableWin giảm ngay lập tức
- [ ] Admin approve → Interviewer nhận email, Win được ghi nhận đã rút
- [ ] Admin reject → Interviewer nhận email kèm lý do, Win unlock về available
- [ ] Interviewer huỷ pending request → Win unlock về available ngay
- [ ] Thay đổi commission rate → booking cũ không bị ảnh hưởng
- [ ] Không thể rút nhiều hơn availableWin (kể cả khi request race condition)
- [ ] Booking DISPUTED không tạo commission cho đến khi Admin resolve
- [ ] Admin manual credit/refund bắt buộc nhập reason và tạo audit log
