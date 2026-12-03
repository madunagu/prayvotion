# Pinned dependencies

Record versions after compatibility testing (plan §3, §20). Do not assume newest
packages are mutually compatible.

| Component | Version | Notes |
|---|---|---|
| PHP | 8.2.x | Laravel 12 requires PHP ^8.2 |
| Laravel | ^12.0 | API framework |
| Flutter | 3.38.10 | Channel stable |
| Dart | 3.10.9 | Ships with Flutter above |
| PostgreSQL + PostGIS | 16 / 3.4 | Source of truth / geospatial |
| Redis | 7-alpine | Queues + cache |
| Meilisearch | v1.11 (Community, MIT) | Search; verify edition/licence |
| S3 storage | MinIO RELEASE.2024-12-18… (local, licence review pending) | Private objects |
| Nginx | 1.27-alpine | Reverse proxy / delivery |

Application package versions (Sanctum, Spatie Permission, riverpod, go_router, dio,
drift, just_audio, etc.) are pinned in each app's dependency manifest and updated only
with a compatibility note. See `apps/api/composer.json` and `apps/mobile/pubspec.yaml`.
