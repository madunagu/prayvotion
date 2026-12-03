# Local setup

## Prerequisites
Docker + Compose, PHP 8.2 + Composer 2, Flutter 3.38 (Dart 3.10), Git.

## Steps
1. `cp .env.example .env` and set `DB_PASSWORD`, `MEILISEARCH_KEY`, `S3_KEY`, `S3_SECRET`.
2. `cp apps/api/.env.example apps/api/.env`; generate an app key with
   `php artisan key:generate` after `composer install`.
3. `docker compose up -d` — starts Postgres+PostGIS, Redis, Meilisearch, MinIO, the API,
   Horizon and Nginx. Verify with `docker compose ps`.
4. API: `cd apps/api && composer install && php artisan migrate && php artisan serve`.
5. Mobile: `cd apps/mobile && flutter pub get && flutter run`. Point the app at
   `http://<host>:8000/api/v1` via the dev config.

## Environments
Separate buckets, databases, keys and search indexes per environment. Never copy
production media or personal data into development without sanitisation.

## Operational notes
- Queue workers use Redis/Horizon; transcription/ffmpeg are separate queues with
  resource limits (Phase 5).
- Meilisearch index settings and synonyms are version-controlled; rebuild runbook is
  in `docs/operations/search-rebuild.md` (Phase 8).
- MinIO is for local use pending licence review (ADR-0002).
