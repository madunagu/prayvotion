# Prayvotion — cross-platform music & video streaming platform

A self-hosted, production-minded streaming platform. Registered users upload audio or
video, receive an editable metadata/transcript draft, and submit it for administrator
approval. Unapproved media stays private; approved media becomes searchable and
streamable. A single logical media item has multiple playback representations
(audio, video, quality variants, transcripts) that share one playback timeline.

Implementation blueprint: [`plan.md`](plan.md). Agent rules: [`AGENTS.md`](AGENTS.md).
Live execution status: [`PROGRESS.md`](PROGRESS.md).

## Repository layout

```
apps/
  api/       Laravel 12 modular monolith (PHP 8.2) — source of truth
  mobile/    Flutter app (primary user experience)
  web/       Next.js (React, App Router, TS) **user-facing web platform** —
             same core features for web users; Laravel `/api/v1` is the source of
             truth; server-side authorization; no unapproved media exposed.
services/
  media-worker/          FFmpeg/ffprobe processing worker (planned, Phase 5)
  transcription-worker/  faster-whisper worker (planned, Phase 5)
infrastructure/
  nginx/ docker/ monitoring/ scripts/
docs/
  architecture/ api/ operations/ adr/
design/
  Figma reference, design tokens, component mapping, validation docs
```

## Stack

| Area | Selection |
|---|---|
| Mobile | Flutter / Dart, Riverpod, go_router, Dio, Drift |
| Playback | `UnifiedMediaPlayer` abstraction; just_audio adapter + native Media3/AVPlayer bridge (ADR pending, Phase 1) |
| Backend | Laravel 12 (PHP 8.2), Sanctum, Spatie Permission |
| Data | PostgreSQL + PostGIS, Redis queues/Horizon |
| Search | Self-hosted Meilisearch Community Edition (MIT) |
| Media | FFmpeg/ffprobe, HLS, faster-whisper (self-hosted) |
| Storage | Private S3-compatible object storage |
| Delivery | Nginx signed byte-range / protected HLS |
| Ops | Docker Compose, Prometheus/Grafana, OpenAPI |

Versions are pinned per `docs/architecture/dependencies.md`. Do not assume newer
packages are mutually compatible.

## Local development

Prerequisites: Docker + Compose, PHP 8.2 + Composer, Flutter 3.x, Git.

```bash
cp .env.example .env
cp apps/api/.env.example apps/api/.env
docker compose up -d                 # Postgres+PostGIS, Redis, Meilisearch, S3, Nginx
cd apps/api && composer install && php artisan migrate && php artisan serve
cd apps/mobile && flutter pub get && flutter run
```

See [`docs/operations/local-setup.md`](docs/operations/local-setup.md) for details and
[`docs/adr/`](docs/adr/) for architecture decisions.

## Testing

```bash
cd apps/api && php artisan test        # backend (SQLite in-memory for portability)
cd apps/mobile && flutter test         # unit/widget tests
```

Infrastructure-dependent (Postgres/PostGIS, S3, Meilisearch, ffmpeg) and
physical-device playback tests are documented but require external services/devices.

## People hierarchy

Every surface involving people is an **ordered list of people with labelled
roles**, backed by one canonical person model (`artists`, shown as *Ministers*):

- **On a track** (`media_artists`): ministers/singers credited on the song,
  ordered by `display_order`, each with a machine `contribution_role` and a
  display `role_label` (e.g. Lead Vocalist).
- **Featured at events** (`event_artists`): the people featured at an event,
  ordered and labelled the same way.
- **Church teams** (`organisation_artists`): the team of a church/
  organisation, ordered and labelled (e.g. Worship Leader).

Browsing a minister aggregates everything linked to them via
`GET /api/v1/catalogue/artists/{id}/profile` — songs/videos (with their track
role), featured events, and church teams — published media only. Upload
drafts confirm people as entity candidates; admin approval applies the
confirmed hierarchy atomically with publication. Full schema:
[`docs/architecture/people-hierarchy-schema.md`](docs/architecture/people-hierarchy-schema.md).

## Ground rules

Uploads are never public. Authorization is enforced server-side in policies/services.
Originals are immutable and private. Public search/playback only ever expose approved
content. See `AGENTS.md` for the full list.

## Implementation status

People hierarchy (tracks/events/church teams), upload→processing→draft→review pipeline (including admin review queue + mobile My Uploads cascade), and the Flutter foundations are complete and verified where noted below.

Phase 0 (bootstrap), Phase 2 (identity/permissions), Phase 3 (catalogue), Phase 4
(upload orchestration & private storage), Phase 5 (media processing & transcription),
Phase 6 (editable drafts & editorial workflow), Phase 7 (unified playback production),
Phase 8 (search & discovery), Phase 9 (playlists/library/feed), Phase 10 (offline
downloads & data saver) and the Flutter foundations are complete and verified. See
`PROGRESS.md` for the full dashboard and what is verified vs. deferred.
