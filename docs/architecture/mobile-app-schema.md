# Prayvotion mobile app — intricate schema (client + API contract)

> Companion to `plan.md` §5 and §7. This is the **implementation schema** for the
> Flutter app: domain objects, local persistence, server contract, navigation, state
> machines, and the visual token map. It is intentionally detailed so UI work can be
> reviewed without guessing. No Figma values are claimed: the supplied `screen.png`
> cannot be read by this model, so iOS styling below is platform-conventional, not a
> Figma extraction (plan §5.3.5).
>
> **Design language:** `docs/architecture/design-language.md` defines the three
> product signatures (one-sided rounded overlapping borders, collapsing slivers,
> contextual rounded bottom sheets) and the Now Playing hero / sheet-tabs pattern.

---

## 1. Layering and ownership

```
lib/
  app/            app.dart, router.dart, theme/ (tokens), localization/ (later)
  core/           api, auth (secure token), database (Drift — later), downloads,
                  errors, network, permissions, playback, settings, storage, widgets
  features/       home, discovery, search, player, library, playlists, downloads,
                  uploads, submissions, ministers, artists, events, organisations,
                  venues, locations, profile, settings, admin (optional)
    <feature>/
      data/       models, repositories, data_sources
      domain/     entities, repositories, use_cases
      presentation/ controllers, screens, widgets
```

Rules (plan §5.1): Riverpod providers for DI/state; repositories own data-source
coordination; widgets never call Dio directly; business rules stay out of widgets;
platform-native code stays behind interfaces (`UnifiedMediaPlayer`,
`PlatformDownloader`, `UploadRepository`).

---

## 2. Domain entities (client view)

### 2.1 Media (canonical logical entity)
| Field | Type | Source | Notes |
|---|---|---|---|
| id | String (ULID) | `GET /media/{id}` | One logical item; one timeline |
| title | String | API | Searchable; confirmed value from draft |
| description | String? | API | |
| media_type | `audio \| video` | API | Drives available modes |
| duration_ms | int? | API | Canonical timeline length |
| primary_language | String? | API | ISO-ish code, e.g. `en` |
| publication_status | enum | API | `draft`/`pending_review`/`rejected`/`published`/`unpublished` |
| is_public | bool | API | Never assume; re-checked server-side |
| owner_id | String | API | |
| artists/events/organisations/genres | List\<String\> | API | Denormalised display names |

### 2.2 Playback descriptor (`GET /media/{id}/playback`)
| Field | Type | Notes |
|---|---|---|
| media_id | String | |
| duration_ms | int | |
| package_version | int | Stable, incrementing |
| available_modes | Set\<PlaybackMode\> | `audio`, `video` |
| manifest.url | String | **Short-lived signed**; refresh before expiry |
| manifest.expires_in | int | seconds |
| manifest.protected_children | List\<{object_key,url}\> | Every HLS child signed, not just master |
| audio_renditions / video_renditions | List\<RenditionDescriptor\> | id/bitrate/codec/width/height |
| transcript.available/version/language | bool/int?/String? | Current version only |
| download_entitlement | bool | |
| unavailable response | 409 | Client shows processing/unavailable state |

### 2.3 Playback state (single app-level session)
`PlaybackState` = snapshot + queue + currentIndex + mode + quality + speed +
repeatMode + shuffle + dataSaver + descriptor.
Invariants: one session; mode/quality changes preserve mediaId/position/play
state/queue/speed; no player disposal on screen disposal; manual pause ≠
interruption; audio-only fallback when video unavailable offline.

### 2.4 Transcript segments (`GET /media/{id}/transcript?from_ms&to_ms`)
Bounded window only. Segment = `id`, `sequence`, `start_ms`, `end_ms`, `text`,
`segment_type` (`speech`/`sung_lyric`/`unknown`), `confidence?`, `is_machine_generated`.
Active-line lookup uses binary search over ordered `start_ms` (`LyricsSync`).
Machine speech transcript is labelled and is **not** verified lyrics.

### 2.5 Search result
`type` (`media` | `transcript_segment`), `id`, `title`, `excerpt`, `match_type`
(`exact`/`typo`/`alias`/`prefix`), `start_ms`/`end_ms`, `transcript_version`,
`segment_id`, `language`. Transcript hit → `/media/{id}?t={start_ms}`.

### 2.6 Upload task (local + server)
Server `UploadSession`: id, owner_id, idempotency_key, intended_media_type,
original_filename, declared_mime_type/size, expected_checksum, storage_disk,
object_key (opaque), multipart_upload_id, part_size, total_parts, completed_parts[],
state, expiry, failure_code/message, verified_object_key.
Client `UploadTask`: local file ref, state machine, bytes/parts progress, retry
count, last error. Client never sets approval state or storage keys.

Editorial states (separate enum): `draft`, `awaiting_details`,
`ready_for_submission`, `pending_approval`, `approved`, `rejected`,
`needs_revision`, `withdrawn`. Submission status surface: uploading, processing,
draft ready, awaiting submission, pending review, needs revision, approved,
rejected, processing failed.

### 2.7 Library
Playlist = id, title, description, visibility, ordered items (`position`). Playlist
detail: cover, title, description, track count, play/shuffle/download actions,
ordered track list (plan §5.2.1). Liked = media ids. Follows = `(type,id)` where
type ∈ artists/organisations/events/users. History = milestone records (coalesced;
not per-tick), clearable.

### 2.8 Downloads
`DownloadRecord` = mediaId, mode, rendition, localAssetId, status, bytesReceived,
totalBytes, checksum, createdAt, completedAt, lastError, kind
(`explicit` | `cache`). Explicit survives restart and is never evicted; cache is
LRU/size/age evictable. Playlist offline state = partial/full/none. Wi-Fi-only and
data-saver policy gate starts.

### 2.9 Settings (non-sensitive preferences only)
`AppSettings` = dataSaver, wifiOnlyDownloads, autoplay, videoPreviewsOnMobileData,
downloadQuality. Auth token is **not** here: it is in `flutter_secure_storage`.

---

## 3. Local persistence schema (Drift/SQLite — target, not yet wired)

| Table | Key | Columns | Purpose |
|---|---|---|---|
| `downloads` | `local_asset_id` | media_id, mode, rendition, status, bytes_received, total_bytes, checksum, created_at, completed_at, last_error, kind | Durable downloads; explicit vs cache |
| `download_queue` | `id` | media_id, priority, state, added_at | Queue/priority |
| `playlist_snapshots` | `playlist_id` | title, description, item_count, fetched_at | Offline metadata |
| `playlist_snapshot_items` | `(playlist_id, media_id)` | position, downloaded | Partial availability |
| `recent_history` | `id` | media_id, played_at, position_ms, completed, source | Recently played; milestone only |
| `catalogue_cache` | `(type, entity_id)` | name, aliases_json, fetched_at | Cached directory metadata |
| `user_preferences` | `key` | value_json | Settings (no secrets) |
| `upload_tasks` | `id` | local_path, filename, size, mime, state, completed_parts_json, retry_count, last_error | Resumable uploads |
| `pending_interactions` | `id` | kind, payload_json, created_at, sync_state | Queue safe actions only |

Migrations are versioned; explicit downloads are never deleted by cache eviction.

---

## 4. Server API surface used by the app

Base injected at build time (`PRAYVOTION_API_BASE`). All responses JSON envelopes.
UTC ISO-8601. Correlation ID via `X-Request-Id`.

| Method | Path | Auth | Client use |
|---|---|---|---|
| POST | `/auth/login`, `/auth/register` | no | Token → secure storage |
| POST | `/auth/logout` | yes | Clear token |
| GET | `/me` | yes | Profile identity |
| GET | `/home?page&limit` | yes | Home feed + reasons |
| GET | `/search?q&scope&limit` | optional | Global search + timestamp |
| GET | `/media/{id}` | policy | Media detail |
| GET | `/media/{id}/playback` | optional | Descriptor |
| GET | `/media/{id}/transcript?from_ms&to_ms` | yes | Lyrics window |
| GET | `/catalogue/{type}?q` | optional | Ministers/events/orgs |
| GET | `/catalogue/artists/{id}/profile` | optional | Minister: media (track role/order), featured events, church teams |
| GET | `/media/{id}/cascade` | auth | Processing cascade (probe→variants/images→transcription→draft→review) |
| GET | `/me/media` | auth | My songs (own uploads, all states) |
| GET/POST | `/playlists` | yes | Library playlists |
| POST | `/playlists/{id}/reorder` | yes | Ordered tracks |
| GET/POST/DELETE | `/library/likes`, `/library/follows`, `/library/history` | yes | Library/activity |
| GET/POST | `/uploads`, `/uploads/{id}/sign`, `/uploads/{id}/complete` | yes | Upload flow |
| GET/POST/PATCH | `/submissions`, `/submissions/{id}`, `/submissions/{id}/submit` | yes | Draft/submit |

Deny rules: no unapproved media in public responses; client cannot set approval,
role, storage path or publication state.

---

## 5. Navigation graph (plan §5.2)

Bottom destinations (independent stacks, state preserved):
`/home`, `/search`, `/library`, `/ministers`, `/profile`.

Root/secondary routes (no sixth tab):
`/now-playing`, `/media/:id?t=`, `/playlists/:id`, `/ministers/:id` (canonical profile), `/ministers/:id/church`,
`/events/:id`, `/uploads`, `/uploads/:id/editor`, `/settings`,
`/submissions/:id`. Small contextual tasks use bottom sheets (quality, queue,
add-to-playlist, sort/filter, track actions); multi-step forms use routes.

Mini-player is global above bottom nav whenever a session exists; immersive Now
Playing hides bottom nav. Deep links open media at `start_ms`.

---

## 6. Widget/component map (iOS-conventional, not Figma-derived)

| Concept | Flutter widget |
|---|---|
| Screen shell | `CupertinoPage` + `SafeArea` + `AppScaffold` |
| Section header | `AppSectionHeader` (semantic text styles) |
| Card | `AppCard` ( ThemeExtension radii/shadows ) |
| Primary action | `AppPrimaryButton` (min 44dp target) |
| Segmented tabs | `CupertinoSegmentedControl` / `AppSegmentedControl` |
| Switch | `CupertinoSwitch` with semantic label |
| Async states | `AppAsyncState` (loading/empty/error/offline/retry) |
| Media/minister row | `AppListRow` with `Hero` artwork |
| Lyrics line | `LyricLineTile` (AnimatedContainer active state) |
| Mini-player | global `MiniPlayer` with linear progress |
| Page transition | `CupertinoPage` swipe-back; `AnimatedSwitcher` for content |

Design tokens are a `ThemeExtension` (`AppTokens`) mapping **system semantic
colors** (from `Theme.of`/`CupertinoColors`) + spacing scale, radii, motion
durations and type scale. No raw hex is scattered in widgets.

---

## 7. State machines

Upload task:
`selecting → validating → requestingSession → uploading → completing →
processing → draftReady → awaitingSubmission → pendingReview →
{approved|rejected|needsRevision}`; failure → `processingFailed` (retryable).

Editorial: see §2.6; transitions server-side only.

Playback: `load/play/pause/seek/next/previous`, mode/quality changes preserve the
session; `handleTrackEnd` respects repeat off/all/one.

Download: `queued → downloading → completed | paused | failed`; `retry` reuses the
local id; explicit vs cache lifetime separated.

---

## 8. Accessibility & motion contract

- Semantic labels on icon buttons/sliders/segmented controls; min 44×44 targets.
- Text scaling respected (no fixed-height text rows); dark/light via system theme.
- Status not colour-only (icon + text). Reduced motion: `AppMotion` durations can be
  zeroed by platform setting; animations use standard iOS curves.
- Loading/empty/error/offline/retry states via `AppAsyncState`; skeletons sparingly.

---

## 9. Verification matrix (after implementation)

`flutter analyze`, `flutter test`, device build/install, Home feed from server,
Search timestamp jump, audio demo + lyrics highlight, Library tabs, Ministers search,
Profile/My Uploads/Submissions, Settings toggles, dark mode, large text, swipe-back.
Record results in `PROGRESS.md`; never claim Figma parity without frame access.
