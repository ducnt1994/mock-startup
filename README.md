# Mock Interview Platform — Monorepo

## Cấu trúc project

```
mock-main/
├── apps/
│   ├── landing-page/   # Next.js 15 · App Router · Tailwind v4 · shadcn Base
│   ├── admin/          # React (Vite) · Tailwind v4 · shadcn Base
│   └── backend/        # NestJS · TypeScript
├── libs/
│   └── design-system/  # Shared tokens & components
├── docs/               # PRD documents
└── package.json        # npm workspaces root
```

## Chạy từng app

```bash
# Landing page (Next.js) — http://localhost:3000
npm run dev:landing

# Admin (React/Vite) — http://localhost:5173
npm run dev:admin

# Backend (NestJS) — http://localhost:3001
npm run dev:backend
```

## Tech stack

| App | Framework | Styling | UI Library |
|-----|-----------|---------|------------|
| landing-page | Next.js 15 App Router | Tailwind v4 | shadcn Base |
| admin | React + Vite | Tailwind v4 | shadcn Base |
| backend | NestJS | — | — |
| design-system | — (shared lib) | — | — |
