# apps/web — Prayvotion user-facing web platform

A Next.js (App Router, TypeScript) web app for people who prefer web. It reuses the
Laravel `/api/v1` contract; **all authorization is enforced server-side** and no
unapproved media is ever exposed. This is a user platform, not only an admin tool.

## Features
- Auth (login/register/logout) with token in `localStorage` (web demo; production
  should use HttpOnly secure cookies from the API).
- Home feed with reasons; Search (debounced, scopes, recents, lyric timestamp jumps).
- Library: playlists (with detail), liked media, listening history + clear.
- Ministers directory with role filters and follow.
- Media detail: HLS playback via `hls.js`, quality/mode controls, Like, lyrics /
  transcript panel with tap-to-seek and machine-generated labelling.
- My Uploads: file selection + upload session creation (direct byte upload requires
  real signed object storage; dev fake adapter cannot serve bytes).
- Settings: data saver, Wi-Fi-only, autoplay, video previews, default quality.
- Responsive light/dark design system, animations and reduced-motion support.

## Run
```bash
NEXT_PUBLIC_API_BASE_URL=http://127.0.0.1:8000/api/v1 npm run dev
npm run lint
npm run build
```
Requires Node ≥22.13.0 (or ≥24); tested with Node v22.6.0 on a clean install.

## Status
`npm run lint` and `npm run build` pass; all key routes returned HTTP 200 against a
live Laravel API. Visual browser validation is `[!]` (no browser connected here).
