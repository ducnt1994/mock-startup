# MVP Implementation Plan — Mock Interview Platform

## 1. Product Flow

MVP là marketplace mock interview cho 2 nhóm user chính: `CANDIDATE` và `INTERVIEWER`. `ADMIN` chỉ phục vụ vận hành.

Luồng end-to-end:

1. User đăng nhập bằng Google và hoàn thiện profile.
2. User chọn role `CANDIDATE`, `INTERVIEWER`, hoặc cả hai.
3. Interviewer hoàn tất onboarding và chờ Admin duyệt.
4. Candidate tìm Interviewer, xem lịch, gửi booking intake và đặt slot.
5. Candidate thanh toán booking bằng Win.
6. Candidate và Interviewer tham gia phòng video theo booking.
7. Interviewer gửi feedback sau session.
8. Booking chuyển `COMPLETED`, hệ thống tính commission và credit ví Interviewer.
9. Candidate xem feedback, review Interviewer, có thể rebook/report nếu cần.
10. Admin quản lý approval, users, bookings, payments, withdrawals, reviews, config và audit logs.

## 2. Phase Plan

### Phase 1 — Foundation

- Google OAuth, JWT access token, refresh token HttpOnly cookie.
- Complete profile: phone, role, locale, CV optional.
- Candidate profile: `targetRole`, `seniorityLevel`, `mainGoal`, `resumeUrl`.
- Role switcher cho user có nhiều roles.
- Interviewer onboarding: bio, expertise, years of experience, price, CV, LinkedIn, current company, job title, interview types, languages, timezone.
- Admin approve/reject Interviewer với reason.
- i18n infrastructure cho tiếng Việt trước, sẵn sàng thêm tiếng Anh.

### Phase 2 — Discovery And Booking Core

- Interviewer setup weekly availability, timezone preview và block-date exceptions.
- Generate available slots trong 4 tuần tới.
- Candidate listing và detail page cho Interviewer.
- Candidate booking intake: CV/JD, target company/role, interview type, notes.
- Booking lock 10 phút, payment bằng Win, meeting room generation.
- Booking lifecycle chuẩn:
  - `PENDING_PAYMENT`
  - `CONFIRMED`
  - `IN_PROGRESS`
  - `AWAITING_FEEDBACK`
  - `COMPLETED`
  - `CANCELLED`
  - `REFUNDED`
  - `NO_SHOW`
  - `DISPUTED`
- Reschedule request trước 24h: proposer tạo request, bên còn lại accept/reject, giữ nguyên giá booking.
- No-show policy: phân biệt candidate no-show, interviewer no-show, cả hai no-show.

### Phase 3 — Payment, Wallet And Refund

- Candidate wallet, top-up bằng PayOS, transaction history.
- MVP fallback: Admin manual credit Win có audit reason, dùng được trước khi PayOS production-ready.
- Booking debit/refund bằng Win, không hoàn tiền thật trong MVP.
- Interviewer wallet: `pendingWin`, `availableWin`.
- Commission engine sau khi booking `COMPLETED`.
- Platform ledger ghi nhận platform fee.
- Withdrawal request theo window W1/W2, Admin approve/reject.
- Refund policy cho cancel, no-show và lỗi kỹ thuật.

### Phase 4 — Session And Feedback

- Candidate/Interviewer join room từ booking `CONFIRMED`.
- Room mở sớm nhất 15 phút trước giờ bắt đầu.
- Pre-session technical checklist: camera, mic, network, timezone reminder.
- WebRTC P2P với Socket.IO signaling.
- In-room controls: camera, mic, screen share, chat, timer, end session.
- Sau khi end session, booking chuyển `AWAITING_FEEDBACK`.
- Interviewer submit feedback thủ công: strengths, improvements, advice, rating.
- Sau feedback, booking chuyển `COMPLETED` và trigger commission.
- Recording/transcript là v1.1 hoặc optional MVP; feedback thủ công phải hoạt động kể cả khi transcript fail.

### Phase 5 — Review, Notification And Admin Operations

- Candidate review Interviewer sau booking `COMPLETED`.
- Rating ảnh hưởng listing.
- Interviewer có thể phản hồi public 1 lần trên review.
- Saved Interviewer và rebook CTA.
- Report/dispute flow cho cả Candidate và Interviewer.
- Notification email và in-app cho booking, reminder, feedback, payment, withdrawal, approval.
- Admin dashboard, config, audit logs, moderation.

## 3. UX Additions

Candidate:

- Guided onboarding theo mục tiêu phỏng vấn.
- Upload/chọn CV/JD trước khi booking.
- Recommend Interviewer theo target role, seniority, expertise và slot gần nhất.
- Save/favorite Interviewer.
- Clear refund/no-show policy trước khi confirm booking.
- Post-session actions: xem feedback, review, rebook, report.

Interviewer:

- Profile quality checklist.
- Booking detail có candidate context.
- Quick feedback templates.
- Dashboard hôm nay: upcoming sessions, pending feedback, wallet summary.
- Earnings breakdown: gross, commission, net, pending date.
- Reschedule suggestion thay vì chỉ cancel.

Both:

- Reschedule flow.
- Pre-session message thread.
- Calendar invite `.ics`.
- Timezone display nhất quán.
- Session lifecycle timeline trên booking detail.
- Dispute/report flow.

## 4. MVP Defaults

- Launch locale: `vi`.
- Win refund về ví Win, không hoàn tiền thật.
- PayOS là payment gateway chính, nhưng Admin manual credit là fallback MVP.
- Recording/transcript không chặn luồng feedback/completion.
- Commission chỉ tính khi booking chuyển `COMPLETED`.
- Review chỉ mở sau `COMPLETED`.
- Mọi thao tác tiền và admin write action phải có audit log.
