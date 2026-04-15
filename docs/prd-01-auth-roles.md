# PRD-01: Authentication & Role Management

**Phase:** 1  
**Priority:** P0 — Foundation  
**Status:** Draft

---

## 1. Overview

Hệ thống xác thực dựa trên Google OAuth 2.0. Một tài khoản có thể đảm nhiệm nhiều roles (ADMIN, CANDIDATE, INTERVIEWER) đồng thời. Người dùng bắt buộc hoàn thiện profile khi đăng nhập lần đầu.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Visitor | Tôi muốn đăng nhập bằng Google để không cần tạo mật khẩu | P0 |
| US-02 | New User | Tôi muốn hoàn thiện profile (phone, role) sau lần đăng nhập đầu | P0 |
| US-03 | User | Tôi muốn switch giữa các roles trong cùng tài khoản | P0 |
| US-04 | User | Tôi muốn chọn ngôn ngữ hiển thị ưu tiên | P1 |
| US-05 | User | Tôi muốn đăng xuất an toàn khỏi hệ thống | P0 |
| US-06 | Admin | Tôi muốn xem và quản lý danh sách tất cả users | P1 |

---

## 3. Functional Requirements

### 3.1 Google OAuth Flow

- **FR-01:** Hệ thống chỉ hỗ trợ đăng nhập qua Google OAuth 2.0, không có form email/password.
- **FR-02:** Sau khi Google callback, backend kiểm tra email đã tồn tại chưa:
  - **Chưa có:** Tạo user mới → chuyển đến trang `/complete-profile`
  - **Đã có:** Login → issue JWT → redirect về trang dashboard theo role active
- **FR-03:** Access token TTL = 15 phút. Refresh token TTL = 7 ngày, lưu trong HttpOnly cookie.
- **FR-04:** Refresh token rotation: mỗi lần refresh issue ra token mới, token cũ bị revoke (lưu trong Redis).

### 3.2 Profile Completion (New User)

- **FR-05:** Bắt buộc nhập: số điện thoại (validate định dạng VN).
- **FR-06:** Bắt buộc chọn ít nhất 1 role ban đầu: CANDIDATE hoặc INTERVIEWER (hoặc cả 2).
- **FR-07:** Upload CV (PDF, max 5MB) — optional cho Candidate, khuyến nghị cho Interviewer.
- **FR-08:** Chọn ngôn ngữ ưu tiên (mặc định: Tiếng Việt).
- **FR-09:** Sau khi hoàn tất, gán role(s) và redirect:
  - Chỉ CANDIDATE → `/candidate/dashboard`
  - Chỉ INTERVIEWER → `/interviewer/onboarding` (pending approval)
  - Cả 2 → `/candidate/dashboard` (có thể switch sang interviewer view)
- **FR-10:** Nếu user chọn role CANDIDATE, profile có thể thu thập thêm thông tin định hướng phỏng vấn:
  - **Target role** (VD: Frontend Engineer, Backend Engineer, Product Manager) — optional
  - **Seniority level** (Intern, Junior, Middle, Senior, Lead) — optional
  - **Main goal** (luyện behavioral, coding, system design, resume review, offer prep) — optional
  - **Resume URL** — optional, dùng lại khi tạo booking intake

### 3.3 Role Switching

- **FR-11:** Nếu user có nhiều roles, hiển thị role switcher ở navbar.
- **FR-12:** Role active được lưu trong access token claim `activeRole`.
- **FR-13:** Switching role không cần đăng xuất; issue lại access token với `activeRole` mới.
- **FR-14:** ADMIN role không được chọn qua self-service; chỉ được gán bởi ADMIN khác hoặc seeded.

### 3.4 Session Management

- **FR-15:** Người dùng có thể xem danh sách các sessions đang active (device info, last seen).
- **FR-16:** Người dùng có thể revoke bất kỳ session nào từ xa.
- **FR-17:** Sau 30 ngày không hoạt động, session tự động hết hạn.

---

## 4. Non-Functional Requirements

- **NFR-01:** Thời gian response cho login callback < 500ms (p95).
- **NFR-02:** Refresh token phải lưu trong HttpOnly, Secure, SameSite=Strict cookie.
- **NFR-03:** Rate limit: tối đa 10 lần login attempt / phút / IP.
- **NFR-04:** Tất cả JWT phải được ký bằng RS256 (asymmetric).

---

## 5. API Endpoints

```
GET  /auth/google                    → redirect đến Google OAuth
GET  /auth/google/callback           → xử lý callback, issue token
POST /auth/refresh                   → refresh access token
POST /auth/logout                    → revoke refresh token
POST /auth/switch-role               → đổi active role
PUT  /users/me/profile               → hoàn thiện profile lần đầu
GET  /users/me                       → lấy thông tin user hiện tại
GET  /users/me/sessions              → danh sách sessions
DELETE /users/me/sessions/:sessionId → revoke session
```

Admin:
```
GET  /admin/users                    → danh sách users (paginated, filter by role)
GET  /admin/users/:id                → chi tiết user
PATCH /admin/users/:id/roles         → cập nhật roles
DELETE /admin/users/:id              → soft delete user
```

---

## 6. Data Model

```prisma
User {
  id, email, name, phone, avatarUrl
  locale: String @default("vi")
  targetRole: String?
  seniorityLevel: String?
  mainGoal: String?
  resumeUrl: String?
  isActive: Boolean @default(true)
  completedProfile: Boolean @default(false)
  createdAt, updatedAt
}

UserRole { userId, role }           // ADMIN | CANDIDATE | INTERVIEWER

RefreshToken {
  id, userId, tokenHash, deviceInfo
  expiresAt, revokedAt, createdAt
}
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Phone number phải là số VN hợp lệ (regex: `/(03|05|07|08|09)[0-9]{8}/`) |
| BR-02 | Một email chỉ có thể có 1 tài khoản |
| BR-03 | ADMIN role không thể tự gán |
| BR-04 | User bị deactivate không thể login, nhận lỗi 403 kèm message |
| BR-05 | Interviewer chưa được approved vẫn login được nhưng không hiển thị trên listing |

---

## 8. UI/UX Requirements

- Trang login: chỉ có nút "Đăng nhập với Google", không có form.
- Trang complete-profile: stepper 3 bước (Info → Role → Language).
- Với Candidate, stepper hiển thị thêm phần "Interview Goals" sau khi chọn role Candidate.
- Role switcher: dropdown trên navbar, hiển thị avatar + tên role hiện tại.
- Toast notification khi switch role thành công.

---

## 9. Acceptance Criteria

- [ ] User đăng nhập lần đầu → bắt buộc thấy trang complete-profile
- [ ] User đã có profile → login thành công, redirect đúng dashboard theo role
- [ ] Token hết hạn → tự động refresh không cần user can thiệp
- [ ] Switch role → navbar và sidebar cập nhật ngay, không reload trang
- [ ] User bị deactivate → nhận thông báo "Tài khoản bị khoá" khi đăng nhập
- [ ] Refresh token cũ sau khi đã rotate → trả về 401
- [ ] Candidate có thể lưu target role, seniority, main goal và resume để dùng lại khi booking
