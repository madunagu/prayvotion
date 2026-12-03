# apps/web — Prayvotion Next.js (user-facing web platform)

A Next.js (React, App Router, TypeScript) web app that is **user-facing**, not merely
an admin tool. It reuses the Laravel `/api/v1` contract as the single source of truth;
**all authorization is server-side** and no unapproved media is ever exposed.

## Intent (from `plan.md`)
For people who prefer web, the app aims to offer the same core capabilities as the
Flutter mobile app:
- Personalised discovery + global search (incl. lyric/transcript **timestamp jumps**)
- Persistent player with audio/video modes and quality controls
- Playlists, likes, follows, listening history
- Uploads with editable drafts and submission-status tracking
- Downloads where the web platform allows
- Ministers / artists / events / organisations / venues / locations browsing
- Profile / settings

Admin/moderation tools may live here or in a responsive Laravel admin panel; never
authorized only in the client.

## Status
Scaffolded (`create-next-app`, Next 16 + React 19 + TS). `npm install`, `npm run lint`
and `npm run build` are verified. Feature screens are not yet implemented; the default
template page is still in place. **Design tokens are not invented** — the provided
`design/screen.png` reference cannot be read by this model; apply a textual spec.

## Environment
Requires Node `>=22.13.0` (or `>=24`). This environment has Node v22.6.0; a clean
`rm -rf node_modules package-lock.json && npm install` was used to install.

```bash
npm install
npm run dev    # http://localhost:3000
npm run lint
npm run build
```
