# Backup, disaster recovery & restore drill (Phase 11)

## What must be backed up
- **PostgreSQL** — source of truth (users, roles, media, submissions, transcripts,
  catalogue, pivots, outbox, audit logs). Automated daily backups + point-in-time
  recovery (WAL) where available.
- **Object storage** — private originals + versioned renditions/packages. Replication
  and/or object versioning. Published derivatives are regenerable from originals;
  originals are NOT removable by cleanup.
- **Meilisearch** — treat as rebuildable. Persist config but recover by
  `php artisan search:rebuild` from PostgreSQL.
- **Redis** — recoverable cache/queue; not durable business storage. Failed jobs must
  remain visible/inspectable.
- **Secrets** — app key, DB creds, S3 keys, Meilisearch key kept in a secrets store;
  never in source control.

## Restore procedure
1. Provision a clean environment; restore `.env`/secrets.
2. Restore the latest PostgreSQL snapshot and replay WAL to the target point in time.
3. Run `php artisan migrate --force`.
4. Restore object storage (or re-sync replicas); verify a sample original + a
   published rendition package retrieve byte-for-byte and checksums match.
5. Rebuild search: `php artisan search:rebuild`, then `php artisan search:index-outbox`.
6. Re-seed nothing in production; roles/permissions/aliases are in DB.
7. Reconnect Redis; restart Horizon; inspect failed jobs (`horizon`, failed_jobs).
8. Smoke test: `/up`, `/api/v1/health`, `/api/v1/search`, `/api/v1/media/{id}/playback`.

## Restore drill (must be executed in staging, not assumed)
- Schedule a periodic restore-test to a disposable environment.
- Record RPO/RTO and verify: database row counts, a sample media original + rendition
  checksum, a published transcript version, and that pending/unpublished content is
  not exposed after restore.
- Confirm no secrets in backups, logs or dumps.

## Environment note
No real database/storage backend is available in this environment; this runbook
documents the procedure. The in-app rebuild/reconciliation commands exist
(`search:rebuild`, `search:index-outbox`); an actual restore drill is `[!]`.
