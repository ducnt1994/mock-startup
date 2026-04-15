# PRD-03: Availability Setup & Booking Flow

**Phase:** 2  
**Priority:** P0  
**Status:** Draft

---

## 1. Overview

Interviewer thiết lập lịch available theo template tuần (recurring). Candidate xem lịch và đặt các slot 60 phút. Hệ thống quản lý toàn bộ vòng đời của một booking từ `PENDING_PAYMENT` đến `COMPLETED`, bao gồm reschedule, no-show và dispute.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Interviewer | Tôi muốn thiết lập các khung giờ có thể phỏng vấn trong tuần | P0 |
| US-02 | Interviewer | Tôi muốn block một ngày cụ thể mà không xoá template | P1 |
| US-03 | Candidate | Tôi muốn tìm kiếm Interviewer theo expertise và khoảng giá | P0 |
| US-04 | Candidate | Tôi muốn xem lịch trống của Interviewer trước khi đặt | P0 |
| US-05 | Candidate | Tôi muốn chọn nhiều slot liên tiếp để đặt session dài hơn | P1 |
| US-06 | Candidate | Tôi muốn ghi chú cho Interviewer khi đặt lịch | P1 |
| US-07 | Candidate | Tôi muốn huỷ booking trước 24h và nhận lại Win | P0 |
| US-08 | Interviewer | Tôi muốn xem danh sách upcoming booking của mình | P0 |
| US-09 | Both | Tôi muốn nhận email nhắc nhở 24h trước buổi phỏng vấn | P1 |
| US-10 | Both | Tôi muốn đề xuất đổi lịch trước 24h nếu không thể tham gia đúng giờ | P1 |
| US-11 | Candidate | Tôi muốn gửi CV/JD, target role và mục tiêu trước buổi phỏng vấn | P0 |
| US-12 | Both | Tôi muốn thấy chính sách refund/no-show rõ ràng trước khi xác nhận booking | P0 |

---

## 3. Functional Requirements

### 3.1 Availability Template (Interviewer)

- **FR-01:** Interviewer thiết lập lịch tại `/interviewer/availability` bằng grid tuần (Monday–Sunday × 07:00–22:00, mỗi ô = 1 slot 60 phút).
- **FR-02:** Interviewer click vào ô để toggle available/unavailable. Có thể chọn nhiều ô cùng lúc (click-drag).
- **FR-03:** Template được lưu dưới dạng `AvailabilityTemplate` (recurring weekly).
- **FR-04:** Thay đổi template **không ảnh hưởng** đến các `AvailableSlot` đã được generate và chưa bị book.
- **FR-05:** Interviewer có thể block một ngày cụ thể (exception) — tất cả slot trong ngày đó bị ẩn tạm thời với Candidate.
- **FR-05a:** UI availability luôn hiển thị timezone hiện tại của Interviewer và preview cách Candidate ở timezone khác sẽ nhìn thấy slot.

### 3.2 Slot Generation (System Job)

- **FR-06:** Một cron job chạy mỗi ngày lúc 00:00 generate `AvailableSlot` cụ thể theo ngày cho **4 tuần tới** (configurable) dựa trên template.
- **FR-07:** Không generate slot trong quá khứ hoặc trong vòng **2 giờ tới** (buffer thời gian).
- **FR-08:** Khi template thay đổi, job re-generate các slot **chưa bị book** trong tương lai.
- **FR-09:** Slot đã bị book sẽ không bao giờ bị xoá hoặc overwrite bởi job.

### 3.3 Interviewer Discovery (Candidate)

- **FR-10:** Trang `/interviewers` hiển thị danh sách Interviewer đã được APPROVED.
- **FR-11:** Filter: Expertise (multi-select), Price range (Win), Rating (stars), Availability (có slot trong tuần này).
- **FR-12:** Sort by: Rating (cao nhất), Price (thấp nhất), Mới nhất.
- **FR-13:** Mỗi card hiển thị: Avatar, tên, expertise tags, price/slot, avg rating, số lượng reviews.
- **FR-14:** Trang chi tiết `/interviewers/:id` hiển thị: full bio, expertise, kinh nghiệm, reviews, và calendar chọn slot.
- **FR-14a:** Hệ thống có thể gợi ý Interviewer phù hợp dựa trên target role, seniority, expertise, interview type, rating, price và slot gần nhất của Candidate.

### 3.4 Booking Flow

- **FR-15:** Candidate chọn slot(s) từ calendar của Interviewer. Calendar hiển thị timezone của Candidate (auto-detect).
- **FR-16:** Mỗi slot = 60 phút. Candidate có thể chọn nhiều slot **liên tiếp** (2–3 slot = 2–3 tiếng liên tục).
- **FR-17:** Slot đã được người khác book không hiển thị (greyed out).
- **FR-18:** Sau khi chọn slot, Candidate xác nhận: tổng Win, mô tả ngắn gửi Interviewer (optional), chính sách refund/no-show và số dư còn lại.
- **FR-18a:** Booking intake cho phép Candidate gửi:
  - CV/resume đã upload hoặc upload mới
  - JD hoặc target company/role
  - Interview type: Behavioral, Coding, System Design, Resume Review, Career Coaching
  - Seniority target
  - Câu hỏi/mục tiêu cụ thể cho buổi phỏng vấn
- **FR-19:** Hệ thống kiểm tra balance Win của Candidate. Nếu không đủ → hiển thị thông báo "Nạp thêm Win" kèm shortcut.
- **FR-20:** Nếu đủ Win: tạo `Booking` với trạng thái `PENDING_PAYMENT` và **lock slot trong 10 phút** (dùng Redis). Sau 10 phút không verify → tự động unlock.
- **FR-21:** Trừ Win từ `CandidateWallet`, tạo `WalletTransaction` (type: BOOKING_DEBIT), cập nhật Booking → `CONFIRMED`.
- **FR-22:** Generate WebRTC room ID và lưu vào `Booking.meetingRoomId`.
- **FR-23:** Gửi email xác nhận kèm meeting link cho cả Candidate và Interviewer.

### 3.5 Cancellation

- **FR-24:** Candidate có thể huỷ booking đang CONFIRMED tại `/candidate/bookings/:id`.
- **FR-25:** **Huỷ trước 24h:** Hoàn lại 100% Win vào ví. Booking → `REFUNDED`.
- **FR-26:** **Huỷ sau 24h:** Không hoàn Win. Booking → `CANCELLED`. No-show được xử lý riêng trong mục 3.7.
- **FR-27:** Interviewer có thể huỷ booking bất kỳ lúc nào → Candidate được hoàn 100% Win, Interviewer bị ghi nhận `cancellation_count`.
- **FR-28:** Gửi email thông báo huỷ cho cả hai bên.
- **FR-29:** Slot bị huỷ được giải phóng và hiển thị lại cho Candidates khác.

### 3.6 Reschedule

- **FR-30:** Candidate hoặc Interviewer có thể tạo yêu cầu đổi lịch khi booking đang `CONFIRMED` và còn hơn 24 giờ trước giờ bắt đầu.
- **FR-31:** Người tạo request chọn slot mới còn trống và nhập lý do.
- **FR-32:** Bên còn lại có thể accept hoặc reject request.
- **FR-33:** Khi accept: booking chuyển sang slot mới, giữ nguyên `amountWin`, giải phóng slot cũ, lock/book slot mới.
- **FR-34:** Khi reject hoặc request hết hạn: booking giữ lịch cũ.
- **FR-35:** Mỗi booking chỉ có 1 reschedule request đang `PENDING` tại một thời điểm.

### 3.7 No-Show And Dispute

- **FR-36:** Nếu Candidate không join sau 15 phút từ giờ bắt đầu và Interviewer đã join đúng hạn → Booking → `NO_SHOW`, Candidate không được refund.
- **FR-37:** Nếu Interviewer không join sau 15 phút từ giờ bắt đầu và Candidate đã join đúng hạn → Booking → `NO_SHOW`, Candidate được refund 100%, Interviewer bị ghi nhận no-show.
- **FR-38:** Nếu cả hai không join sau 15 phút → Booking → `NO_SHOW`, không refund tự động; Admin có thể override sau khi xem evidence.
- **FR-39:** Candidate hoặc Interviewer có thể report/dispute một booking trong vòng 48 giờ sau session/no-show.
- **FR-40:** Khi dispute được tạo, Booking → `DISPUTED`; Admin xử lý refund/complete/cancel bằng override có audit log.

### 3.8 Reminders

- **FR-41:** Email reminder gửi **24 giờ trước** buổi phỏng vấn cho cả hai bên.
- **FR-42:** Email reminder gửi **1 giờ trước** kèm link vào phòng WebRTC.

---

## 4. Non-Functional Requirements

- **NFR-01:** Calendar trên trang Interviewer phải load trong < 1 giây (cache available slots theo interviewer).
- **NFR-02:** Slot lock phải atomic (dùng Redis SETNX để tránh race condition khi nhiều Candidate cùng book cùng slot).
- **NFR-03:** Tất cả datetime lưu ở UTC trong DB, hiển thị theo timezone local của user.

---

## 5. API Endpoints

Interviewer:
```
GET    /interviewer/availability/template        → lấy template hiện tại
PUT    /interviewer/availability/template        → cập nhật template
POST   /interviewer/availability/block-date      → block ngày cụ thể
DELETE /interviewer/availability/block-date/:date → unblock ngày
GET    /interviewer/bookings                     → danh sách booking (filter: upcoming | past)
GET    /interviewer/bookings/:id                 → chi tiết booking
```

Candidate:
```
GET  /interviewers                               → danh sách (filter, sort, paginate)
GET  /interviewers/:id                           → profile + available slots (theo date range)
POST /bookings                                   → tạo booking
GET  /candidate/bookings                         → danh sách booking
GET  /candidate/bookings/:id                     → chi tiết
POST /candidate/bookings/:id/cancel              → huỷ booking
POST /bookings/:id/reschedule                    → tạo yêu cầu đổi lịch
POST /bookings/:id/reschedule/:requestId/accept  → chấp nhận đổi lịch
POST /bookings/:id/reschedule/:requestId/reject  → từ chối đổi lịch
POST /bookings/:id/report                        → report/dispute booking
```

---

## 6. Data Model

```prisma
AvailabilityTemplate {
  id, interviewerId
  dayOfWeek: Int      // 0=Sun ... 6=Sat
  startHour: Int      // 0-23
  startMinute: Int    // 0 hoặc 30 (MVP chỉ dùng 0)
  isActive: Boolean
  @@unique([interviewerId, dayOfWeek, startHour, startMinute])
}

AvailabilityException {
  id, interviewerId
  date: DateTime      // ngày bị block
  reason: String?
}

AvailableSlot {
  id, interviewerId
  startAt: DateTime   // UTC
  endAt: DateTime     // startAt + 60 phút
  isBooked: Boolean @default(false)
  booking: Booking?
}

Booking {
  id, candidateId, interviewerId, slotId
  status: BookingStatus
  amountWin: Int        // Win đã trả (snapshot tại thời điểm book)
  candidateNotes: String?
  resumeUrl: String?
  jdUrl: String?
  targetCompany: String?
  targetRole: String?
  seniorityLevel: String?
  interviewType: String?
  goals: String?
  meetingRoomId: String?
  cancelledAt: DateTime?
  cancelledBy: String?   // userId
  cancellationReason: String?
  createdAt, updatedAt
}

enum BookingStatus {
  PENDING_PAYMENT CONFIRMED IN_PROGRESS AWAITING_FEEDBACK COMPLETED CANCELLED REFUNDED NO_SHOW DISPUTED
}

RescheduleRequest {
  id, bookingId, proposedBy
  newSlotId
  reason: String?
  status: RescheduleStatus
  expiresAt: DateTime
  respondedBy: String?
  respondedAt: DateTime?
  createdAt: DateTime
}

enum RescheduleStatus {
  PENDING ACCEPTED REJECTED EXPIRED CANCELLED
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Slot chỉ hiển thị nếu `startAt` > now + 2h |
| BR-02 | Candidate không thể book slot của chính mình (nếu cũng là Interviewer) |
| BR-03 | Candidate không thể có 2 booking CONFIRMED trùng thời gian |
| BR-04 | Interviewer không thể có 2 booking CONFIRMED trùng thời gian |
| BR-05 | Slot lock timeout = 10 phút (Redis TTL) |
| BR-06 | Huỷ trước 24h = hoàn 100%; sau 24h = không hoàn |
| BR-07 | Interviewer huỷ → luôn hoàn tiền + ghi nhận vào lịch sử |
| BR-08 | Giá trong booking là snapshot tại thời điểm book, không thay đổi khi Interviewer cập nhật giá |
| BR-09 | Reschedule chỉ được tạo trước giờ bắt đầu > 24h và chỉ 1 request PENDING per booking |
| BR-10 | Candidate no-show → không refund; Interviewer no-show → refund 100%; cả hai no-show → Admin review |
| BR-11 | Booking DISPUTED không được tự động commission cho đến khi Admin resolve |

---

## 8. UI/UX Requirements

- Calendar: dùng weekly view, highlight slot trống (xanh), đã book (xám), đang lock (vàng).
- Khi chọn slot: panel bên phải hiển thị tóm tắt (slot, giá Win, ghi chú).
- Confirm dialog: hiển thị rõ số Win sẽ bị trừ và số dư còn lại.
- Confirm dialog: hiển thị rõ refund/no-show policy trước khi Candidate xác nhận.
- Trang booking detail: timeline trạng thái + nút huỷ/reschedule/report theo điều kiện.
- Interviewer booking detail hiển thị Candidate context: CV/JD, target role, seniority, goals, notes.
- Mobile: calendar chuyển sang day-picker + list view.

---

## 9. Acceptance Criteria

- [ ] Interviewer set template → slots xuất hiện trên calendar Candidate sau tối đa 1h (job cycle)
- [ ] Candidate chọn slot → slot bị lock 10 phút, Candidate khác không thể chọn
- [ ] Thanh toán thành công → Candidate và Interviewer đều nhận email confirm với meeting link
- [ ] Candidate huỷ trước 24h → Win được hoàn về ví ngay lập tức
- [ ] Candidate huỷ sau 24h → Win không được hoàn, nhận thông báo rõ ràng
- [ ] Interviewer huỷ → Candidate hoàn tiền 100%, cả 2 nhận email
- [ ] Slot bị huỷ → xuất hiện lại trên calendar của Candidates khác
- [ ] Race condition: 2 Candidate cùng book cùng slot → chỉ 1 thành công, 1 nhận lỗi "Slot đã được đặt"
- [ ] Reschedule được accept → booking giữ nguyên giá, chuyển sang slot mới, slot cũ được giải phóng
- [ ] Candidate no-show → không refund; Interviewer no-show → Candidate refund 100%
- [ ] Booking DISPUTED → commission bị giữ lại cho tới khi Admin resolve
