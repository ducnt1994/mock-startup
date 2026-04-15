# PRD-02: Interviewer Onboarding & Admin Approval

**Phase:** 1  
**Priority:** P0  
**Status:** Draft

---

## 1. Overview

Luồng onboarding dành cho người dùng muốn trở thành Interviewer. Sau khi đăng ký, Interviewer phải được Admin phê duyệt thủ công trước khi hiển thị trên hệ thống và có thể nhận booking.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | New Interviewer | Tôi muốn điền thông tin chuyên môn để đăng ký làm Interviewer | P0 |
| US-02 | New Interviewer | Tôi muốn biết trạng thái đơn đăng ký của mình | P0 |
| US-03 | Admin | Tôi muốn xem danh sách Interviewer đang chờ duyệt | P0 |
| US-04 | Admin | Tôi muốn xem chi tiết profile Interviewer trước khi duyệt | P0 |
| US-05 | Admin | Tôi muốn approve/reject với lý do | P0 |
| US-06 | Interviewer | Tôi muốn cập nhật thông tin profile sau khi được duyệt | P1 |
| US-07 | Admin | Tôi muốn suspend một Interviewer đang active | P1 |

---

## 3. Functional Requirements

### 3.1 Interviewer Registration

- **FR-01:** Sau khi tạo tài khoản và chọn role INTERVIEWER, user được redirect đến `/interviewer/onboarding`.
- **FR-02:** Form onboarding bao gồm các trường:
  - **Bio** (textarea, mô tả bản thân, max 1000 ký tự) — bắt buộc
  - **Expertise** (multi-select tags: Backend, Frontend, System Design, Behavioral, Data, Mobile, DevOps, ...) — bắt buộc, chọn tối thiểu 1
  - **Years of Experience** (number, 0–30) — bắt buộc
  - **Price per session** (input Win, min = config `min_price_per_session`) — bắt buộc
  - **CV upload** (PDF, max 5MB) — bắt buộc cho Interviewer
  - **Current company** — optional
  - **Job title** — optional
  - **Interview types** (Behavioral, Coding, System Design, Resume Review, Career Coaching) — bắt buộc, chọn tối thiểu 1
  - **Languages** (VD: vi, en) — bắt buộc, mặc định `vi`
  - **Timezone** — bắt buộc, auto-detect từ browser và cho phép chỉnh
  - **LinkedIn URL** (optional)
- **FR-03:** Sau khi submit, trạng thái là `PENDING_APPROVAL`. Không thể submit lại khi đang pending.
- **FR-04:** Email xác nhận gửi cho Interviewer: "Chúng tôi đã nhận đơn đăng ký của bạn..."
- **FR-05:** Email thông báo gửi cho Admin khi có đơn mới.

### 3.2 Approval Status

- **FR-06:** Interviewer có thể xem trạng thái tại `/interviewer/onboarding/status`:
  - `PENDING_APPROVAL` — đang chờ duyệt
  - `APPROVED` — đã được duyệt, redirect đến dashboard
  - `REJECTED` — bị từ chối kèm lý do từ Admin
- **FR-07:** Nếu bị REJECTED, Interviewer có thể chỉnh sửa thông tin và submit lại (tạo request mới).

### 3.3 Admin Approval Flow

- **FR-08:** Admin vào `/admin/interviewers/pending` để xem danh sách pending.
- **FR-09:** Mỗi item hiển thị: tên, email, expertise, years of exp, ngày submit, link CV.
- **FR-10:** Admin click vào item → xem full profile, bao gồm CV preview.
- **FR-11:** Admin có thể:
  - **Approve:** Trạng thái → `APPROVED`, Interviewer xuất hiện trên listing.
  - **Reject:** Phải nhập lý do (bắt buộc). Trạng thái → `REJECTED`.
- **FR-12:** Email thông báo kết quả gửi cho Interviewer ngay sau khi admin xử lý.
- **FR-13:** Admin có thể filter danh sách theo: `PENDING | APPROVED | REJECTED | SUSPENDED`.

### 3.4 Interviewer Profile Management (Post-Approval)

- **FR-14:** Interviewer đã được duyệt có thể cập nhật: Bio, Expertise, LinkedIn.
- **FR-15:** Interviewer đã được duyệt có thể cập nhật: Current company, Job title, Interview types, Languages, Timezone.
- **FR-16:** Khi Interviewer cập nhật Price, thay đổi chỉ áp dụng cho **booking mới**; các booking cũ giữ giá gốc.
- **FR-17:** Việc thay đổi CV sau khi duyệt không cần duyệt lại.

### 3.5 Suspend Interviewer

- **FR-18:** Admin có thể suspend một Interviewer đang APPROVED.
- **FR-19:** Khi bị suspend: không xuất hiện trên listing, không nhận booking mới, các booking đã confirm vẫn diễn ra bình thường.
- **FR-20:** Admin có thể un-suspend để restore về APPROVED.

### 3.6 Profile Quality Checklist

- **FR-21:** Dashboard Interviewer hiển thị checklist chất lượng profile gồm: Bio, Expertise, CV, Price, Interview types, Languages, Timezone.
- **FR-22:** Checklist không chặn booking nếu Interviewer đã APPROVED, nhưng dùng để gợi ý hoàn thiện profile.

---

## 4. Non-Functional Requirements

- **NFR-01:** CV upload phải được scan virus trước khi lưu (dùng ClamAV hoặc 3rd party).
- **NFR-02:** CV lưu ở private storage (không public URL trực tiếp), access qua signed URL.
- **NFR-03:** Thời gian xử lý approval từ phía Admin ≤ 2 ngày làm việc (SLA guideline, không enforce tự động ở MVP).

---

## 5. API Endpoints

Interviewer:
```
POST /interviewer/onboarding           → submit đơn đăng ký
GET  /interviewer/onboarding/status    → xem trạng thái
PUT  /interviewer/profile              → cập nhật profile (post-approval)
POST /interviewer/profile/cv           → upload/replace CV
```

Admin:
```
GET  /admin/interviewers               → danh sách (filter by status)
GET  /admin/interviewers/:id           → chi tiết + CV signed URL
POST /admin/interviewers/:id/approve   → approve
POST /admin/interviewers/:id/reject    → reject (body: { reason })
POST /admin/interviewers/:id/suspend   → suspend
POST /admin/interviewers/:id/unsuspend → unsuspend
```

---

## 6. Data Model

```prisma
InterviewerProfile {
  id, userId
  bio, expertise[], yearsOfExp
  pricePerSlot: Int       // Win
  cvUrl: String
  currentCompany: String?
  jobTitle: String?
  interviewTypes: String[]
  languages: String[]     // VD: ["vi", "en"]
  timezone: String
  linkedinUrl: String?
  status: InterviewerStatus
  rejectionReason: String?
  approvedAt: DateTime?
  approvedBy: String?
  suspendedAt: DateTime?
  suspendedBy: String?
  avgRating: Float?
  totalReviews: Int @default(0)
  submittedAt: DateTime
  updatedAt: DateTime
}

enum InterviewerStatus {
  PENDING_APPROVAL
  APPROVED
  REJECTED
  SUSPENDED
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Interviewer chưa APPROVED không hiển thị trên public listing |
| BR-02 | Giá tối thiểu per slot = giá trị trong `PlatformConfig.min_price_per_session` |
| BR-03 | Admin reject phải để lại lý do, lưu vào `rejectionReason` |
| BR-04 | Interviewer bị SUSPENDED không nhận booking mới nhưng booking hiện tại vẫn valid |
| BR-05 | Mỗi lần re-submit sau rejection là một version mới, giữ lịch sử các lần submit |

---

## 8. UI/UX Requirements

- Form onboarding: multi-step (Step 1: Bio & Expertise → Step 2: Experience & Price → Step 3: Documents).
- Expertise: tag-selector có thể search và tự thêm tag mới.
- Status page: checklist/timeline hiển thị quá trình duyệt (Profile submitted → Under review → Approved/Rejected).
- Admin list: badge màu theo status (vàng = pending, xanh = approved, đỏ = rejected, xám = suspended).
- Interviewer dashboard hiển thị profile quality checklist sau khi được duyệt.

---

## 9. Acceptance Criteria

- [ ] Interviewer submit form → nhận email xác nhận, trạng thái hiển thị PENDING
- [ ] Admin thấy notification / badge khi có pending request mới
- [ ] Admin approve → Interviewer nhận email, profile xuất hiện trên public listing
- [ ] Admin reject với lý do → Interviewer nhận email kèm lý do
- [ ] Interviewer bị reject → có thể chỉnh sửa và submit lại
- [ ] Suspend Interviewer → trang profile của họ trả về 404 với public users
- [ ] Giá cũ của bookings đã confirm không bị ảnh hưởng khi Interviewer đổi giá
- [ ] Interviewer thấy checklist chất lượng profile và timezone hiện tại của mình
