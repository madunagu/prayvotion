# Sample media & LRC lyrics (development only)

Do **not** commit audio files, LRC files or absolute paths. This runbook points the
API at local files on the developer machine and streams them through a tokenised,
dev-only endpoint.

## Configure `apps/api/.env`
```dotenv
DEV_MEDIA_ENABLED=true
DEV_MEDIA_TOKEN=change-me
DEV_MEDIA_PUBLIC_BASE=http://10.0.2.2:8000
DEV_MEDIA_LEGACY_DIR="/Users/ekene/Documents/ruach files/legacy"
DEV_MEDIA_DIR="/Users/ekene/Documents/ruach files"
DEV_LRC_DIR="/Users/ekene/Documents/ruach files"
```
- `DEV_MEDIA_PUBLIC_BASE` must be reachable from the emulator (`10.0.2.2`) or browser.
- Audio dirs are scanned server-side only. Clients never supply paths.
- `.lrc` files are matched to audio by **stem name** (e.g. `one-sound.mp3` → `one-sound.lrc`).

## Seed
```bash
php artisan migrate --force
php artisan db:seed --class=Database\\Seeders\\SampleLibrarySeeder
php artisan search:index-outbox
```
This creates published media for each local track, parses LRC headers/timestamps into
transcript segments, adds ministers/events/playlists/likes/follows, and enqueues
search indexing.

## Verify
```bash
curl -H 'Range: bytes=0-1023' \
  http://127.0.0.1:8000/api/v1/dev-media/<per-track-hmac-token>
# expect: HTTP 206 audio/mpeg
```
Per-track tokens are HMAC-SHA256 of the stem using `DEV_MEDIA_TOKEN`; they are stored
in `media_assets.metadata.dev_media_token` and used in playback descriptors.

## Safety
`DEV_MEDIA_ENABLED` defaults to false; the endpoint returns 404 when disabled or when
the token/path is invalid. Never enable this in production.
