# PRD-04: Win Currency & Payment (Top-Up)

**Phase:** 3  
**Priority:** P0  
**Status:** Draft

---

## 1. Overview

"Win" là đơn vị tiền tệ ảo của nền tảng. Candidate nạp tiền thật (VND) vào tài khoản để nhận Win với tỷ lệ quy đổi được cấu hình theo quốc gia. Tích hợp payment gateway VN (PayOS) để xử lý giao dịch nạp tiền.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Candidate | Tôi muốn nạp Win để sử dụng dịch vụ đặt lịch | P0 |
| US-02 | Candidate | Tôi muốn xem số dư ví Win hiện tại | P0 |
| US-03 | Candidate | Tôi muốn xem lịch sử giao dịch ví | P0 |
| US-04 | Candidate | Tôi muốn được hoàn Win nếu booking bị huỷ | P0 |
| US-05 | Admin | Tôi muốn cấu hình tỷ giá Win theo quốc gia | P0 |
| US-06 | Admin | Tôi muốn xem tất cả giao dịch nạp tiền của hệ thống | P1 |
| US-07 | Admin | Tôi muốn thủ công credit Win cho Candidate (hỗ trợ kỹ thuật) | P1 |

---

## 3. Functional Requirements

### 3.1 Win Currency System

- **FR-01:** Tỷ giá Win được lưu trong bảng `CurrencyConfig`, cấu hình theo quốc gia.
  - VD: `{ country: "VN", localCurrency: "VND", localPerWin: 1000 }`
  - Tức là: 1,000 VND = 1 Win.
- **FR-02:** Tỷ giá chỉ có thể thay đổi bởi Admin. Thay đổi **không ảnh hưởng retroactively** đến các giao dịch cũ.
- **FR-03:** Hệ thống tự động detect quốc gia của user dựa trên IP để áp tỷ giá phù hợp (MVP chỉ hỗ trợ VN).
- **FR-04:** Mọi hiển thị giá trên giao diện đều là **Win**, kèm tooltip/chú thích quy đổi sang VND.

### 3.2 Top-Up Flow (Candidate)

- **FR-05:** Candidate vào `/candidate/wallet/topup` chọn gói nạp:
  - Hệ thống cung cấp các gói định sẵn (configurable): 50 Win / 100 Win / 200 Win / 500 Win
  - Candidate cũng có thể nhập số Win tuỳ ý (min = config `min_topup_win`)
- **FR-06:** Hiển thị rõ: số Win sẽ nhận + số VND phải trả.
- **FR-07:** Candidate xác nhận → Backend tạo `TopupTransaction` (status: PENDING) → tạo payment link từ PayOS.
- **FR-08:** Redirect Candidate đến trang thanh toán của PayOS (VietQR / thẻ ATM / thẻ quốc tế).
- **FR-09:** Sau khi thanh toán:
  - **Thành công:** PayOS gửi webhook → Backend verify → cộng Win vào ví → Transaction → SUCCESS.
  - **Thất bại / Hết giờ:** Transaction → FAILED/CANCELLED. Không cộng Win.
- **FR-10:** Candidate được redirect về trang `/candidate/wallet` sau thanh toán, thấy trạng thái giao dịch.
- **FR-11:** Email xác nhận giao dịch nạp Win thành công gửi cho Candidate.
- **FR-11a:** MVP cho phép Admin manual credit Win như fallback vận hành khi PayOS chưa production-ready hoặc khi cần hỗ trợ kỹ thuật.

### 3.3 Webhook & Security

- **FR-12:** Endpoint webhook: `POST /payments/webhook/payos` — không yêu cầu auth JWT, nhưng phải verify chữ ký từ PayOS.
- **FR-13:** Mỗi webhook payload được lưu đầy đủ vào `TopupTransaction.rawWebhookPayload` (để debug/audit).
- **FR-14:** Webhook phải idempotent: nếu nhận cùng 1 transaction ID 2 lần → chỉ xử lý lần đầu, lần sau trả 200 OK ngay.
- **FR-15:** Nếu webhook verify thất bại (sai chữ ký) → trả 400, log cảnh báo.

### 3.4 Wallet Display

- **FR-16:** Trang `/candidate/wallet` hiển thị:
  - Số dư Win hiện tại (to, nổi bật)
  - Quy đổi tương đương VND (nhỏ hơn, phụ)
  - Nút "Nạp thêm Win"
  - Timeline lịch sử giao dịch (paginated, filter by type)
- **FR-17:** Mỗi dòng giao dịch hiển thị: ngày giờ, loại (Nạp tiền / Đặt lịch / Hoàn tiền), số Win thay đổi (+/-), số dư sau giao dịch.

### 3.5 Refund

- **FR-18:** Khi booking bị huỷ đủ điều kiện hoàn tiền (xem PRD-03 BR-06), hệ thống tự động cộng lại Win vào ví Candidate.
- **FR-19:** Tạo `WalletTransaction` (type: REFUND) kèm reference đến bookingId.
- **FR-20:** Không hoàn tiền thật về tài khoản ngân hàng — chỉ cộng lại Win vào ví (Win-only refund).

---

## 4. Non-Functional Requirements

- **NFR-01:** Webhook endpoint phải xử lý trong < 2 giây để tránh PayOS retry.
- **NFR-02:** Tất cả thao tác cộng/trừ Win phải wrap trong database transaction để tránh mất tiền.
- **NFR-03:** PayOS credentials (API key, checksum key) lưu trong environment variable, không commit vào code.
- **NFR-04:** Số dư Win không âm — kiểm tra trước khi trừ, reject nếu không đủ.

---

## 5. API Endpoints

Candidate:
```
GET  /candidate/wallet                   → số dư + lịch sử giao dịch
GET  /candidate/wallet/transactions      → paginated transaction history
POST /candidate/wallet/topup            → tạo lệnh nạp, nhận payment link
GET  /candidate/wallet/topup/:id/status  → kiểm tra trạng thái topup
```

Platform (Webhook):
```
POST /payments/webhook/payos             → nhận webhook từ PayOS (no auth)
```

Admin:
```
GET   /admin/topup-transactions          → tất cả giao dịch (filter, paginate)
GET   /admin/topup-transactions/:id      → chi tiết + raw webhook payload
POST  /admin/candidate/:id/credit-win    → thủ công cộng Win (có audit log)
PATCH /admin/currency-config/:country    → cập nhật tỷ giá Win
```

---

## 6. Data Model

```prisma
CurrencyConfig {
  id, country, localCurrency
  localPerWin: Int            // số tiền local = 1 Win
  isActive: Boolean
  updatedBy: String?
  updatedAt: DateTime
}

CandidateWallet {
  id, userId
  balanceWin: Int @default(0)
}

TopupTransaction {
  id, candidateId
  amountLocal: Int            // VND người dùng trả
  amountWin: Int              // Win nhận được
  country: String
  exchangeRate: Int           // snapshot tỷ giá tại thời điểm giao dịch
  gateway: String             // "PAYOS"
  gatewayOrderId: String @unique
  gatewayTransactionId: String?
  status: PaymentStatus
  rawWebhookPayload: Json?
  createdAt, updatedAt
}

enum PaymentStatus { PENDING SUCCESS FAILED CANCELLED }

WalletTransaction {
  id, walletOwnerId, walletOwnerType
  type: WalletTxType
  amountWin: Int              // dương = nhận, âm = trừ
  balanceAfterWin: Int        // snapshot số dư sau giao dịch
  description: String
  relatedBookingId: String?
  relatedTopupId: String?
  relatedWithdrawalId: String?
  createdAt: DateTime
}

enum WalletTxType {
  TOPUP BOOKING_DEBIT BOOKING_CREDIT WITHDRAWAL REFUND COMMISSION MANUAL_CREDIT
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Số dư Win không được âm; mọi thao tác trừ Win phải check trước |
| BR-02 | Tỷ giá tại thời điểm giao dịch được lưu snapshot trong `TopupTransaction.exchangeRate` |
| BR-03 | Thay đổi tỷ giá trong `CurrencyConfig` không retroactive |
| BR-04 | Webhook idempotency: check `gatewayTransactionId` tồn tại trước khi xử lý |
| BR-05 | Manual credit bởi Admin phải có ghi chú lý do và lưu audit log |
| BR-06 | Refund chỉ bằng Win (không hoàn VND) |
| BR-07 | Minimum topup amount = config `min_topup_win` (VD: 50 Win = 50,000 VND) |
| BR-08 | Manual credit/debit/refund phải chạy trong DB transaction và tạo WalletTransaction |

---

## 8. PayOS Integration Notes

- Dùng PayOS SDK hoặc REST API trực tiếp.
- Flow: Tạo Payment Link → Redirect User → Nhận Webhook.
- Verify webhook bằng HMAC-SHA256 với `checksumKey` từ PayOS.
- Test với PayOS sandbox environment trước khi production.

```typescript
// Verify PayOS webhook signature
function verifyPayOSSignature(payload: object, receivedSignature: string): boolean {
  const data = sortedQueryString(payload);
  const signature = hmacSha256(data, process.env.PAYOS_CHECKSUM_KEY);
  return signature === receivedSignature;
}
```

---

## 9. Acceptance Criteria

- [ ] Candidate chọn gói 100 Win → redirect đến PayOS → thanh toán → ví cộng đúng 100 Win
- [ ] Webhook thất bại → hệ thống retry 3 lần, sau đó log lỗi cho Admin xem
- [ ] Cùng 1 webhook gửi 2 lần → chỉ cộng Win 1 lần
- [ ] Webhook sai chữ ký → bị reject, không cộng Win
- [ ] Admin đổi tỷ giá từ 1000 → 2000 → các nạp tiền mới dùng tỷ giá mới, cũ không đổi
- [ ] Candidate trừ Win dưới 0 → nhận lỗi "Số dư không đủ" kèm số Win thiếu
- [ ] Lịch sử giao dịch hiển thị đúng thứ tự thời gian và số dư sau giao dịch khớp với số dư hiện tại
- [ ] Admin manual credit Win → Candidate thấy balance tăng, transaction có reason/audit log
