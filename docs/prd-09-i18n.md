# PRD-09: Internationalization (i18n)

**Phase:** 1 (infrastructure) → Continuous  
**Priority:** P1  
**Status:** Draft

---

## 1. Overview

Xây dựng hạ tầng i18n ngay từ Phase 1 để tránh refactor lớn sau này. MVP ra mắt chỉ với tiếng Việt. Cấu trúc code phải sẵn sàng để thêm tiếng Anh (và các ngôn ngữ khác) mà không cần thay đổi component.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | User | Tôi muốn xem giao diện bằng tiếng Việt | P0 |
| US-02 | User | Tôi muốn chọn ngôn ngữ ưu tiên trong profile | P1 |
| US-03 | Dev | Tôi muốn thêm ngôn ngữ mới chỉ bằng cách thêm file JSON | P1 |
| US-04 | User | Tôi muốn nhận email thông báo đúng ngôn ngữ ưu tiên | P1 |

---

## 3. Functional Requirements

### 3.1 Frontend (Next.js)

- **FR-01:** Sử dụng `next-intl` library cho Next.js 16 App Router.
- **FR-02:** Locale URL pattern: `/vi/...` (path-based routing, không subdomain).
- **FR-03:** Middleware tự động detect locale:
  1. URL path (`/vi/`, `/en/`)
  2. User preference trong DB (`user.locale`)
  3. `Accept-Language` header
  4. Default: `vi`
- **FR-04:** Tất cả strings trong UI phải dùng `t()` function, không hardcode text.
- **FR-05:** Không hardcode bất kỳ ngôn ngữ cụ thể nào trong component; tất cả phải qua translation key.

### 3.2 File Structure

```
locales/
├── vi/
│   ├── common.json          # nav, buttons, general terms
│   ├── auth.json            # login, profile completion
│   ├── booking.json         # booking flow
│   ├── payment.json         # wallet, topup, win currency
│   ├── interviewer.json     # interviewer-specific strings
│   ├── session.json         # video room, transcript, feedback
│   ├── review.json          # rating, reviews
│   ├── admin.json           # admin panel
│   └── errors.json          # error messages
└── en/                      # cùng cấu trúc, để trống hoặc copy vi (Phase 2+)
    └── ...
```

- **FR-06:** Keys phải dùng dạng `dot.notation`, ví dụ:
  ```json
  // booking.json
  {
    "slot": {
      "select": "Chọn khung giờ",
      "selected": "{count} khung giờ đã chọn",
      "unavailable": "Không còn trống"
    },
    "confirm": {
      "title": "Xác nhận đặt lịch",
      "total": "Tổng: {amount} Win"
    }
  }
  ```
- **FR-07:** Hỗ trợ pluralization và interpolation thông qua `next-intl` built-in:
  ```typescript
  t('booking.slot.selected', { count: 2 })  // "2 khung giờ đã chọn"
  t('booking.confirm.total', { amount: 100 }) // "Tổng: 100 Win"
  ```

### 3.3 Backend (NestJS)

- **FR-08:** Backend trả về error messages đa ngôn ngữ dựa vào `Accept-Language` header.
- **FR-09:** Dùng `i18n` module cho NestJS (`nestjs-i18n`) cho error messages và validation messages.
- **FR-10:** File cấu trúc tương tự frontend, đặt trong `src/i18n/{locale}/{namespace}.json`.

### 3.4 Email

- **FR-11:** Email templates có phiên bản theo locale: `booking-confirmed.vi.hbs`, `booking-confirmed.en.hbs`.
- **FR-12:** Khi gửi email, hệ thống dùng locale từ `user.locale` để chọn template.
- **FR-13:** Nếu không có template cho locale của user → fallback về `vi`.

### 3.5 Date & Number Formatting

- **FR-14:** Tất cả date/time hiển thị theo locale format:
  - `vi`: `29 tháng 3, 2026 lúc 09:00`
  - `en`: `March 29, 2026 at 9:00 AM`
- **FR-15:** Số Win hiển thị format: `1.000 Win` (dấu chấm phân cách hàng nghìn theo locale VN).
- **FR-16:** Dùng `Intl.NumberFormat` và `Intl.DateTimeFormat` của browser, không tự implement.

---

## 4. Non-Functional Requirements

- **NFR-01:** Thêm ngôn ngữ mới chỉ cần: tạo folder `locales/en/` + thêm locale vào config — không sửa component nào.
- **NFR-02:** Translation keys missing phải log warning trong development mode.
- **NFR-03:** Không có hardcoded Vietnamese text trong source code (linted bằng custom ESLint rule trong tương lai).

---

## 5. Implementation Notes

### next-intl Setup

```typescript
// middleware.ts
export default createMiddleware({
  locales: ['vi', 'en'],
  defaultLocale: 'vi',
  localeDetection: true
});

// app/[locale]/layout.tsx
export default async function LocaleLayout({ children, params: { locale } }) {
  const messages = await getMessages();
  return (
    <NextIntlClientProvider locale={locale} messages={messages}>
      {children}
    </NextIntlClientProvider>
  );
}
```

### Usage in Components
```typescript
// Server Component
import { getTranslations } from 'next-intl/server';
const t = await getTranslations('booking');

// Client Component
import { useTranslations } from 'next-intl';
const t = useTranslations('booking');
```

---

## 6. Supported Locales (MVP)

| Locale | Language | Status |
|--------|----------|--------|
| `vi` | Tiếng Việt | ✅ Active |
| `en` | English | 🔲 Structure only, content TBD |

---

## 7. Acceptance Criteria

- [ ] Tất cả text UI trong `/vi/*` hiển thị bằng tiếng Việt
- [ ] Không có hardcoded text Vietnamese trong component files
- [ ] Thêm key mới vào `vi/booking.json` → hiển thị đúng trong UI mà không cần code change
- [ ] Missing translation key → console warning trong dev, fallback to key name trong prod
- [ ] Email gửi cho user với `locale = "vi"` → email bằng tiếng Việt
