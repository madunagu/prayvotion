# Offline downloads & data saver (Phase 10)

## Server contract
- `GET /api/v1/media/{id}/download?mode=audio|video&rendition_id=&data_saver=1`
  (auth required).
- Only **published** media is downloadable. Requires an active `download_entitlements`
  row (granted on first request). `DOWNLOADS_OFFLINE_ENABLED` gates the feature;
  confirm licensing permits offline use.
- Returns a **short-lived signed URL** (`DOWNLOADS_URL_TTL`, default 900s) for a chosen
  rendition, plus rendition id, bitrate, size and checksum. Unavailable renditions are
  rejected; private/pending media is never downloadable.

## Client download manager
- `DownloadManager` over a `DownloadTaskStore` (Drift/SQLite in production) — records
  media id, mode, rendition, local asset id, status, bytes received/total, checksum,
  timestamps, last error. Persisted locally; auth secrets are NOT stored in SQLite.
- Queue + priority; playlist download selection; start/pause/resume/cancel/retry;
  progress; **checksum verification**; `InsufficientStorageException`; resume on
  restart according to platform capability; re-fetch a fresh signed URL on reconnect.
- **Explicit downloads** (`DownloadKind.explicit`) are durable and never removed by
  `evictCache`. Temporary cache (`DownloadKind.cache`) is evicted LRU/age/size;
  orphaned records are cleaned up.
- Offline availability is explicit for the UI: `notDownloaded`, `audioOnly`,
  `videoAndAudio`, `partial`. Partial playlists list which items are unavailable.
- If video isn't downloaded but audio is, audio-only playback remains available.

## Data saver (`DataSaverPolicy`, plan §5.10)
- Auto quality; High/Standard/Low/Minimal; audio-only preference.
- Wi-Fi-only downloads; block downloads on mobile data when Data Saver is on;
  no autoplay; no video downloads by default; conservative image/no-prefetch settings.
- Network state influences defaults, not explicit user choice.

## Platform
Native byte streaming + offline HLS sits behind `PlatformDownloader`. Production
binds Android Media3 `DownloadManager`/`DownloadService` and iOS
`AVAssetDownloadURLSession` offline HLS (plan §5.9, §12). Confirm native offline
support on both platforms on real devices. A `FakePlatformDownloader` is used in tests.

## Environment note
No device/native downloads here. The full `DownloadManager` state machine is
unit-tested; native adapters are documented stubs.
