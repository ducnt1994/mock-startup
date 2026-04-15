# PRD-07: Review & Rating System

**Phase:** 5  
**Priority:** P1  
**Status:** Draft

---

## 1. Overview

Sau khi buổi phỏng vấn hoàn tất (Booking → COMPLETED), Candidate có thể đánh giá sao và viết nhận xét về Interviewer. Admin có quyền chỉnh sửa, ẩn hoặc xoá review. Rating ảnh hưởng đến thứ hạng hiển thị của Interviewer trên trang listing.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Candidate | Tôi muốn đánh giá sao Interviewer sau buổi phỏng vấn | P0 |
| US-02 | Candidate | Tôi muốn viết nhận xét chi tiết về trải nghiệm phỏng vấn | P0 |
| US-03 | Candidate | Tôi muốn xem review tôi đã viết trước đó | P1 |
| US-04 | Visitor | Tôi muốn đọc reviews của Interviewer trước khi đặt lịch | P0 |
| US-05 | Admin | Tôi muốn xem tất cả reviews của hệ thống | P0 |
| US-06 | Admin | Tôi muốn chỉnh sửa nội dung review không phù hợp | P0 |
| US-07 | Admin | Tôi muốn ẩn hoặc xoá review vi phạm | P0 |
| US-08 | Admin | Tôi muốn xem lịch sử các thay đổi trên một review | P1 |
| US-09 | Interviewer | Tôi muốn xem tất cả reviews về mình | P1 |
| US-10 | Interviewer | Tôi muốn phản hồi công khai một lần với review của Candidate | P1 |

---

## 3. Functional Requirements

### 3.1 Submitting a Review

- **FR-01:** Review form xuất hiện trên trang `/candidate/bookings/:id` sau khi Booking → `COMPLETED` và Interviewer đã gửi feedback.
- **FR-02:** Candidate chỉ có thể review **1 lần** cho mỗi booking (1–1 relationship).
- **FR-03:** Review gồm:
  - **Rating:** 1–5 sao (bắt buộc)
  - **Comment:** văn bản (optional, max 1000 ký tự)
- **FR-04:** Review có thể submit trong vòng **30 ngày** sau khi Booking → COMPLETED. Sau đó lock.
- **FR-05:** Sau khi submit, `InterviewerProfile.avgRating` và `totalReviews` được recalculate ngay.
- **FR-06:** Candidate **không thể tự sửa review** sau khi đã submit. Chỉ Admin mới có thể chỉnh sửa.

### 3.2 Displaying Reviews

- **FR-07:** Trang public `/interviewers/:id` hiển thị danh sách reviews (chỉ visible = true).
- **FR-08:** Reviews hiển thị theo thứ tự mới nhất trước.
- **FR-09:** Mỗi review hiển thị: số sao, comment, tên viết tắt của Candidate (không lộ full name), thời gian.
- **FR-10:** Hiển thị tổng hợp: avg rating (dạng số + dạng sao), phân bổ rating (bar chart 1–5 sao).
- **FR-11:** Reviews phân trang (10 per page), có thể load more.
- **FR-12:** Review đã bị admin edit hiển thị badge "Đã chỉnh sửa bởi hệ thống" nhưng **không hiển thị nội dung gốc** với public.
- **FR-12a:** Nếu Interviewer đã phản hồi review, public hiển thị response ngay dưới review.

### 3.3 Interviewer Response

- **FR-13:** Interviewer có thể phản hồi công khai **1 lần** cho mỗi review thuộc booking của mình.
- **FR-14:** Response tối đa 1000 ký tự.
- **FR-15:** Interviewer có thể edit response trong vòng 24 giờ sau khi tạo.
- **FR-16:** Admin có thể hide/edit/delete response vi phạm với audit log.

### 3.4 Admin Moderation

- **FR-17:** Admin xem tất cả reviews tại `/admin/reviews` với filter: Interviewer, Rating, Status (visible/hidden), Is Edited.
- **FR-18:** Admin có thể **ẩn review** (set `isVisible = false`):
  - Review không còn xuất hiện với public
  - `avgRating` được recalculate không tính review này
  - Candidate không nhận thông báo (silent)
- **FR-19:** Admin có thể **chỉnh sửa comment** của review:
  - Lưu `originalComment` (bản gốc trước khi edit) vào `editHistory`
  - Lưu `editedBy` (admin userId) và `editedAt`
  - Comment gốc không bao giờ bị xoá vĩnh viễn (audit trail)
- **FR-20:** Admin có thể **xoá review** (hard delete):
  - Confirmation dialog với cảnh báo "Xoá vĩnh viễn, không recover được"
  - `avgRating` và `totalReviews` recalculate
  - Lưu audit log: ai xoá, khi nào, review gốc là gì
- **FR-21:** Admin có thể **unhide** review đã ẩn.

### 3.5 Rating Calculation

- **FR-22:** `avgRating` = trung bình cộng của tất cả Reviews có `isVisible = true`.
- **FR-23:** Recalculate sau mỗi sự kiện: thêm review, ẩn/unhide review, xoá review.
- **FR-24:** Nếu Interviewer chưa có review → `avgRating = null`, không hiển thị sao trên listing (hiển thị "Chưa có đánh giá").

---

## 4. Non-Functional Requirements

- **NFR-01:** `avgRating` lưu denormalized trong `InterviewerProfile` để tránh N+1 query khi hiển thị listing.
- **NFR-02:** Recalculation của `avgRating` phải wrap trong transaction với insert/update của review.
- **NFR-03:** Admin edit/delete phải có audit log không thể xoá.

---

## 5. API Endpoints

Candidate:
```
POST /bookings/:bookingId/review      → submit review
GET  /bookings/:bookingId/review      → xem review mình đã viết
```

Public:
```
GET  /interviewers/:id/reviews        → danh sách reviews (paginated)
GET  /interviewers/:id/rating-summary → avg + distribution
```

Interviewer:
```
GET  /interviewer/reviews             → tất cả reviews về mình
POST /interviewer/reviews/:id/response → phản hồi review
PUT  /interviewer/reviews/:id/response → sửa response trong 24h
```

Admin:
```
GET    /admin/reviews                 → tất cả reviews (filter, paginate)
GET    /admin/reviews/:id             → chi tiết + edit history
PATCH  /admin/reviews/:id             → edit comment
DELETE /admin/reviews/:id             → hard delete
POST   /admin/reviews/:id/hide        → ẩn review
POST   /admin/reviews/:id/unhide      → hiện lại review
```

---

## 6. Data Model

```prisma
Review {
  id, bookingId @unique
  candidateId, interviewerId
  rating: Int                     // 1-5
  comment: String?
  isVisible: Boolean @default(true)
  editedBy: String?               // admin userId
  editedAt: DateTime?
  editHistory: ReviewEditHistory[]
  response: ReviewResponse?
  createdAt: DateTime
}

ReviewResponse {
  id, reviewId @unique
  interviewerId
  content: String
  isVisible: Boolean @default(true)
  editedAt: DateTime?
  createdAt: DateTime
}

ReviewEditHistory {
  id, reviewId
  previousComment: String?
  previousIsVisible: Boolean
  changedBy: String               // admin userId
  changeType: ReviewChangeType    // EDIT_COMMENT | HIDE | UNHIDE | DELETE
  changedAt: DateTime
  reason: String?
}

enum ReviewChangeType { EDIT_COMMENT HIDE UNHIDE DELETE }

ReviewDeleteLog {                 // Tồn tại dù review đã bị xoá
  id
  originalReviewId: String
  bookingId, candidateId, interviewerId
  rating: Int
  comment: String?
  deletedBy: String
  deletedAt: DateTime
  reason: String?
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Chỉ submit review khi Booking ở trạng thái COMPLETED |
| BR-02 | Mỗi booking chỉ có 1 review (1-1) |
| BR-03 | Deadline submit review: 30 ngày sau Booking COMPLETED |
| BR-04 | `avgRating` chỉ tính các reviews có `isVisible = true` |
| BR-05 | Admin edit phải lưu `originalComment` trước khi ghi đè |
| BR-06 | Hard delete tạo `ReviewDeleteLog` trước khi xoá record |
| BR-07 | Candidate name hiển thị dạng viết tắt: "Nguyễn V. A." (bảo vệ privacy) |
| BR-08 | Hidden review: Interviewer không thấy trên dashboard của mình |
| BR-09 | Interviewer chỉ được public response 1 lần per review và chỉ edit trong 24h |

---

## 8. UI/UX Requirements

- Review form: star picker interactive (click hoặc hover để chọn sao) + textarea.
- Review card: avatar (initials), rating stars, comment, timestamp. Tooltip hiển thị "Đã chỉnh sửa bởi hệ thống" khi hover vào badge.
- Admin review list: filter sidebar + table với badge status.
- Admin edit modal: hiển thị text gốc (readonly) bên trái + text field để nhập version mới bên phải.
- Rating summary: donut chart hoặc horizontal bar chart cho phân bổ 1–5 sao.
- Interviewer response hiển thị dưới review với label "Phản hồi từ Interviewer".

---

## 9. Acceptance Criteria

- [ ] Booking COMPLETED → review form xuất hiện trên trang booking detail của Candidate
- [ ] Submit review → `avgRating` của Interviewer cập nhật trong < 5 giây
- [ ] Rating null → listing hiển thị "Chưa có đánh giá" thay vì 0 sao
- [ ] Admin ẩn review → review biến khỏi public listing, avgRating recalculate
- [ ] Admin edit comment → public thấy comment mới + badge "Đã chỉnh sửa", admin thấy được lịch sử
- [ ] Admin xoá review → `ReviewDeleteLog` được tạo với đầy đủ thông tin gốc
- [ ] Candidate thử submit review sau 30 ngày → nhận lỗi "Đã hết thời hạn đánh giá"
- [ ] Candidate thử submit review lần 2 cho cùng booking → nhận lỗi "Đã đánh giá"
- [ ] Interviewer phản hồi review 1 lần → public thấy response dưới review
