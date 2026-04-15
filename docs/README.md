# PRD Index — Hệ Thống Giả Lập Phỏng Vấn MVP

## Danh Sách PRDs

| File | Feature | Phase | Priority | Status |
|------|---------|-------|----------|--------|
| [PRD-01](./prd-01-auth-roles.md) | Authentication & Role Management | 1 | P0 | Draft |
| [PRD-02](./prd-02-interviewer-onboarding.md) | Interviewer Onboarding & Admin Approval | 1 | P0 | Draft |
| [PRD-03](./prd-03-availability-booking.md) | Availability Setup & Booking Flow | 2 | P0 | Draft |
| [PRD-04](./prd-04-win-currency-payment.md) | Win Currency & Payment (Top-Up) | 3 | P0 | Draft |
| [PRD-05](./prd-05-wallet-commission-withdrawal.md) | Interviewer Wallet, Commission & Withdrawal | 3 | P0 | Draft |
| [PRD-06](./prd-06-webrtc-session.md) | WebRTC Video Session & Feedback | 4 | P0 | Draft |
| [PRD-07](./prd-07-review-rating.md) | Review & Rating System | 5 | P1 | Draft |
| [PRD-08](./prd-08-admin-panel.md) | Admin Panel & Platform Configuration | 5 | P0 | Draft |
| [PRD-09](./prd-09-i18n.md) | Internationalization (i18n) | 1 → Tiếp diễn | P1 | Draft |
| [PRD-10](./prd-10-notifications.md) | Notification System | 2 → 4 | P1 | Draft |

---

## MVP Implementation Plan

Xem plan triển khai tổng hợp tại [mvp-implementation-plan.md](./mvp-implementation-plan.md). File này là lớp điều phối giữa các PRD, dùng để khóa phase, lifecycle booking, các feature bổ sung cho Candidate/Interviewer và các default MVP.

---

## Roadmap 5 Phases

```
Phase 1 — Foundation (Tuần 1–2)
├── PRD-01: Auth & Role System
├── PRD-02: Interviewer Onboarding
└── PRD-09: i18n Infrastructure

Phase 2 — Booking Core (Tuần 3–4)
├── PRD-03: Availability & Booking
└── PRD-10: Email Notifications (basic)

Phase 3 — Payment & Wallet (Tuần 5–6)
├── PRD-04: Win Currency & TopUp
└── PRD-05: Wallet, Commission & Withdrawal

Phase 4 — Video & Session (Tuần 7–8)
├── PRD-06: WebRTC + Feedback thủ công
└── PRD-10: In-App Notifications (real-time)

Phase 5 — Polish & Admin (Tuần 9–10)
├── PRD-07: Review & Rating
└── PRD-08: Admin Panel & Config
```

---

## Dependency Graph

```
PRD-01 (Auth)
  └──► PRD-02 (Onboarding)
  └──► PRD-03 (Booking)
         └──► PRD-04 (Payment/TopUp) ─── cần Booking để deduct
         └──► PRD-05 (Wallet)        ─── cần Booking để credit
         └──► PRD-06 (WebRTC)        ─── cần Booking confirmation
                └──► PRD-07 (Review) ─── cần Session COMPLETED
  └──► PRD-08 (Admin)    ─── overlay toàn bộ các PRD trên
  └──► PRD-09 (i18n)     ─── cross-cutting, bắt đầu ngay từ đầu
  └──► PRD-10 (Notify)   ─── trigger từ events của PRD-02,03,04,05,06
```

---

## Entities Tổng Hợp

| Entity | PRD | Mô tả |
|--------|-----|-------|
| User, UserRole | PRD-01 | Tài khoản người dùng đa role |
| RefreshToken | PRD-01 | JWT refresh token management |
| InterviewerProfile | PRD-02 | Profile + approval status của Interviewer |
| AvailabilityTemplate | PRD-03 | Template lịch theo tuần |
| AvailabilityException | PRD-03 | Ngày nghỉ / block cụ thể |
| AvailableSlot | PRD-03 | Slot cụ thể được generate |
| Booking | PRD-03 | Lịch phỏng vấn |
| RescheduleRequest | PRD-03 | Yêu cầu đổi lịch booking |
| CurrencyConfig | PRD-04 | Tỷ giá Win theo quốc gia |
| CandidateWallet | PRD-04 | Ví Win của Candidate |
| TopupTransaction | PRD-04 | Giao dịch nạp Win |
| WalletTransaction | PRD-04, 05 | Lịch sử giao dịch ví |
| InterviewerWallet | PRD-05 | Ví Win của Interviewer |
| CommissionConfig | PRD-05 | Cấu hình % hoa hồng |
| PlatformLedgerEntry | PRD-05 | Ghi nhận doanh thu platform fee |
| SavedBankAccount | PRD-05 | Tài khoản ngân hàng lưu sẵn |
| WithdrawalRequest | PRD-05 | Lệnh rút tiền |
| InterviewSession | PRD-06 | Session phỏng vấn |
| SessionFeedback | PRD-06 | Feedback từ Interviewer |
| RecordingChunk | PRD-06 | Chunks recording upload |
| SessionReport | PRD-06 | Report/dispute liên quan session |
| Review | PRD-07 | Đánh giá từ Candidate |
| ReviewEditHistory | PRD-07 | Audit trail chỉnh sửa review |
| ReviewDeleteLog | PRD-07 | Log khi xoá review |
| PlatformConfig | PRD-08 | Cấu hình system params |
| ConfigAuditLog | PRD-08 | Lịch sử thay đổi config |
| AdminActionLog | PRD-08 | Audit log hành động admin |
| Notification | PRD-10 | In-app notifications |
| EmailLog | PRD-10 | Lịch sử gửi email |
| NotificationPreference | PRD-10 | Cài đặt thông báo per user |

---

## Tổng Acceptance Criteria: 80+ test cases trải dài 10 PRDs
