# OpenCode Implementation Plan
## Cross-platform music and video streaming platform

**Document purpose:** This plan is intended to be used with OpenCode as the implementation blueprint for a production-minded music/video streaming platform. It defines the product boundaries, architecture, repository structure, mobile-first implementation strategy, backend, media pipeline, editorial workflow, search, playback, offline support, security, testing, deployment, and phased delivery.

**Primary product principle:** A media item is one logical entity with multiple playback representations (audio, video, quality variants, transcripts and metadata). Audio/video mode changes and quality changes should preserve one playback timeline and, where possible, one native playback session.

---

# 1. Product vision and scope

Build a cross-platform streaming platform in which registered users can upload audio or video, receive an automatically generated editable metadata draft, associate the submission with existing artists/events/organisations/venues/locations, and submit it for administrator approval. Unapproved submissions must remain private. Approved media becomes searchable and streamable.

The core user platform is the Flutter mobile application. It must provide:

- A personalised discovery feed.

A **Next.js (React) web platform is also user-facing** (`apps/web`), not merely an admin tool. It must offer the same core user capabilities as the mobile app for people who prefer web: personalised discovery; global search (incl. lyric/transcript timestamp jumps); persistent player with audio/video modes and quality; playlists, likes, follows and history; uploads with editable drafts and submission tracking; downloads where the platform allows; ministers/artists/events/organisation/venue/location browsing; profile/settings. Laravel remains the single API source of truth and enforces all authorization; **no unapproved media is public** on any platform. This Next.js web direction was added on explicit product instruction; it complements, and does not replace, the Flutter app. (The original plan text only specified Flutter + a responsive Laravel admin panel; the Next.js user-facing web app is an added platform.)
- Search by title, artist, event, organisation, location, lyrics and spoken transcription.
- Search results that can jump to the matching timestamp.
- A persistent player with audio-only and video modes.
- Quality controls and data-saving behaviour.
- Playlists, likes, follows and listening history.
- Uploads, editable drafts and submission-status tracking.
- Offline downloads and playlist downloads.
- Reliable background audio playback and system media controls.
- Accessible, responsive and efficient interfaces for variable network conditions.

The server is Laravel/PHP. Media processing and transcription are asynchronous worker workloads. Prefer self-hosted open-source components where practical; external services must be optional adapters rather than hard dependencies.

## 1.1 Product boundaries and non-goals for the first release

Do not initially build:
- A full social network with comments, messaging and live streaming.
- A sophisticated deep-learning recommendation model.
- Automatic music fingerprint identification.
- DRM infrastructure unless licensing agreements require it.
- Microservices for every domain.
- A mandatory paid transcription, search, storage or analytics provider.

Do build clean extension points for these future capabilities.

## 1.2 Core roles

- **Guest:** Browse only content explicitly made public, if guest browsing is enabled.
- **User:** Upload media, manage own drafts/submissions, listen, search, create playlists, download and follow entities.
- **Admin:** Review submissions, request revisions, approve/reject content, maintain catalogue metadata and moderate published content according to assigned permissions.
- **Super Admin:** All admin capabilities plus granting/revoking admin roles and managing privileged system settings.

All registered users may upload. Uploading never makes media public. Admins must not approve their own submissions. Only a Super Admin may grant or revoke administrative roles. Protect the system against removal or demotion of the final active Super Admin.

---

# 2. OpenCode operating instructions

OpenCode should implement this project incrementally. Do not ask an agent to generate the entire application in one pass.

## 2.1 Required working method

For every phase:

1. Read this plan and inspect the existing repository before changing files.
2. Identify the current phase, dependencies and acceptance criteria.
3. Write a short implementation checklist.
4. Implement one bounded vertical slice at a time.
5. Add or update tests with each feature.
6. Run formatting, static analysis, unit tests and relevant integration tests.
7. Report files changed, commands run, test outcomes, known limitations and the next task.
8. Do not silently skip failing tests.
9. Do not invent external API credentials or claim an integration works without testing it.
10. Prefer small, reviewable changes over broad rewrites.

## 2.2 OpenCode project rules

Create an `AGENTS.md` at the repository root containing the following rules:

- Follow the architecture and domain boundaries in `plan.md`.
- Do not introduce paid third-party dependencies where a suitable self-hosted open-source option exists.
- Do not expose private uploads through public storage URLs.
- Do not return unapproved media from public APIs, feeds, search indexes or playback endpoints.
- Enforce authorization in Laravel policies/services, not only in Flutter UI.
- Never trust client-supplied role names, approval status, storage paths, media duration or processing state.
- Use database transactions for multi-record editorial and permission changes.
- Use idempotent background jobs and explicit job retry/failure handling.
- Keep original uploaded files immutable.
- Do not create separate unrelated audio and video identities for the same recording.
- Preserve playback position and queue state when changing playback mode or quality.
- Do not recreate the native player for a rendition change unless the platform implementation requires it and the behaviour is covered by tests.
- Keep platform-specific native code isolated behind Flutter interfaces.
- Do not commit secrets, local media, generated binaries, model weights or production data.
- Add migrations, factories, seeders and tests for database changes.
- Use UTC for persisted timestamps and convert to local time in the UI.
- Document operational requirements for every new worker or infrastructure service.

## 2.3 Definition of done

A feature is done only when:
- Its acceptance criteria are met.
- Server-side authorization is enforced.
- Loading, empty, error and retry states are handled.
- Accessibility and responsive layouts are considered.
- Relevant automated tests exist.
- API contracts and developer documentation are updated.
- Logs do not expose secrets, private URLs or sensitive user data.
- No unrelated regressions are introduced.

---

# 3. Recommended technology stack

| Area | Selection | Notes |
|---|---|---|
| Mobile | Flutter / Dart | Primary user experience |
| Mobile state | Riverpod | Feature-scoped reactive state |
| Navigation | go_router | Declarative routes and guards |
| HTTP | Dio | Interceptors, cancellation, retries |
| Local database | Drift over SQLite | Typed queries and migrations |
| Lightweight preferences | shared_preferences | Non-sensitive settings only |
| Secure credentials | flutter_secure_storage | Tokens/refresh credentials |
| Audio | just_audio | Audio-only player adapter |
| Background audio | audio_service + audio_session | Media notification, interruptions |
| Video | Native Media3 / ExoPlayer and AVPlayer bridge | Shared playback session target |
| Backend | Laravel / PHP | Modular monolith |
| Authentication | Laravel Sanctum | Token-based mobile API |
| Authorization | Laravel Policies/Gates + Spatie Permission | RBAC and granular permissions |
| Database | PostgreSQL | Source of truth |
| Geospatial | PostGIS | Nearby venues/events and location search |
| Search | Meilisearch | Self-hosted indexing and search |
| Queue/cache | Redis + Laravel Queue + Horizon | Async jobs and cache |
| Media processing | FFmpeg / ffprobe | Probe, extract, transcode, package |
| Transcription | faster-whisper or whisper.cpp | Self-hosted; benchmark languages/audio |
| Object storage | S3-compatible storage (evaluate Garage or SeaweedFS; MinIO only after licence review) | Private originals and renditions |
| Reverse proxy | Nginx | TLS, routing, byte-range delivery |
| Containers | Docker Compose initially | Reproducible local/staging setup |
| Monitoring | Prometheus + Grafana | Metrics |
| Error tracking | Self-hosted GlitchTip or Sentry-compatible adapter | Error reporting |
| API documentation | OpenAPI | Generated/maintained contract |

Pin package versions after compatibility testing. Do not assume the latest package versions are mutually compatible.

## 3.1 Important playback decision

`just_audio` is a strong audio package but does not itself render video and does not expose every native HLS track-selection control needed for this product.

Build a Flutter-facing `UnifiedMediaPlayer` abstraction. Initially evaluate two implementations:

1. A `just_audio` adapter for audio-only playback, with native extensions for any missing controls.
2. A unified native player bridge using Android Media3/ExoPlayer and iOS AVPlayer for audio and video in one native session.

The second approach is the target for truly continuous audio/video presentation switching. Keep the abstraction independent of either implementation so the app can use a proven player without changing UI or domain logic.

Do not promise zero-gap transitions until device tests prove it. A native player can preserve the timeline and avoid restarting the media session, but changing stream/rendition can still cause a short rebuffer depending on segment alignment, network and decoder behaviour.

---

# 4. System architecture

Use a modular Laravel monolith plus independently scalable workers.

```text
Flutter mobile app
   | HTTPS / JSON API
   v
Nginx / API gateway
   |
   v
Laravel application
   |-- Authentication and permissions
   |-- Catalogue and editorial workflow
   |-- Upload orchestration
   |-- Playback authorisation and manifests
   |-- Search and discovery
   |-- Playlists and user activity
   |
   +--> PostgreSQL
   +--> Redis / Laravel queues
   +--> Meilisearch
   +--> Private S3-compatible object storage

Queue workers
   |-- FFmpeg media worker
   |-- faster-whisper transcription worker
   |-- metadata/entity extraction worker
   |-- search indexing worker
   |-- recommendation/feed worker

Media delivery
   Flutter app --> authorised manifest / short-lived access
               --> Nginx or object storage/CDN byte-range delivery
```

## 4.1 Source of truth

- PostgreSQL is the source of truth for users, roles, media, metadata, submissions, playlists and activity.
- Object storage contains binary media assets.
- Meilisearch is a derived search index and can be rebuilt from PostgreSQL.
- Redis is ephemeral cache/queue infrastructure, not durable business storage.
- Flutter's SQLite database is a local replica/cache, not the server authority.

## 4.2 Repository strategy

Prefer a monorepo initially:

```text
streaming-platform/
  AGENTS.md
  plan.md
  README.md
  docker-compose.yml
  .env.example

  apps/
    mobile/                 # Flutter
    api/                    # Laravel

  services/
    media-worker/           # FFmpeg orchestration if isolated from Laravel
    transcription-worker/   # Python / faster-whisper

  infrastructure/
    nginx/
    docker/
    monitoring/
    scripts/

  docs/
    architecture/
    api/
    operations/
    adr/
```

If the team prefers separate repositories, preserve the same domain boundaries and keep API contracts in a versioned shared specification.

---

# 5. Mobile application: primary product

The mobile app is the central product, not a thin client for the backend. Its architecture must support persistent playback, intermittent connectivity, large media downloads, background execution and clear upload/review workflows.

> **Implementation schema:** `docs/architecture/mobile-app-schema.md` documents the
> detailed client data model, Drift/SQLite tables, API surface, navigation graph,
> component map, state machines and accessibility contract. Treat it as the working
> companion to §5; keep it current with each mobile slice.

## 5.1 Flutter architecture

Use feature-first, layered architecture. Avoid overengineering every small widget, but keep business rules out of presentation code.

```text
apps/mobile/
  lib/
    app/
      app.dart
      bootstrap.dart
      router.dart
      theme/
      localization/

    core/
      api/
      auth/
      database/
      downloads/
      errors/
      network/
      permissions/
      playback/
      storage/
      widgets/
      utilities/

    features/
      onboarding/
      authentication/
      home/
      discovery/
      search/
      player/
      library/
      playlists/
      downloads/
      uploads/                 # Entered through Profile > My Uploads
      submissions/
      ministers/
      artists/                 # Catalogue performer entities where distinct from ministers
      events/
      organisations/
      venues/
      locations/
      profile/
      settings/
      admin/                 # Optional admin workflows in mobile

    main.dart

  test/
  integration_test/
  android/
  ios/
```

Each feature should use these layers where justified:

```text
feature/
  data/
    models/
    repositories/
    data_sources/
  domain/
    entities/
    repositories/
    use_cases/
  presentation/
    controllers/
    screens/
    widgets/
```

Use Riverpod providers for dependency injection and state. Repositories own data-source coordination. Widgets should not call Dio directly.

> **Timeline content schema:** `docs/architecture/timeline-content-schema.md` defines
> written posts, devotionals (theme → ordered prayer points → scripture references)
> and their place in the unified Home timeline alongside media and events.

> **Comments schema:** `docs/architecture/comments-schema.md` defines one
> server-moderated comment system shared by media (audio/video), posts, devotionals
> and events, with public-only visibility and optional one-level replies.

> **People hierarchy schema:** `docs/architecture/people-hierarchy-schema.md` defines one canonical ordered, labelled people model reused for track credits (`media_artists`), featured-at-event lists (`event_artists`), and church teams (`organisation_artists`), plus the canonical minister profile aggregation (`GET /catalogue/artists/{id}/profile`) and hierarchy writes applied atomically on submission approval.

> **Categories schema:** `docs/architecture/categories-schema.md` defines reusable
> many-to-many categories for media/audio and events, with an allow-listed polymorphic
> pivot and public-only reads.

> **Reactions, filters & event detail schema:** `docs/architecture/reactions-and-filters-schema.md`
> defines comment reactions, public category filtering and the event detail contract.

## 5.2 Mobile navigation and information architecture

Use five primary bottom-navigation destinations. The bottom bar is the top-level map of the product, not a shortcut list for every feature:

1. **Home** – personalised discovery, featured events, continue listening, recommendations, trending media and recently added content.
2. **Search** – global search across songs, lyric matches, video, ministers/singers, events, organisations, venues and locations.
3. **Library** – the user's personal collection: playlists, liked media, downloads and listening history. Use segmented controls or secondary tabs within Library rather than additional bottom-navigation destinations.
4. **Ministers** – discover ministers, worship leaders, singers and other catalogue people; open their profiles and browse their songs, videos and events.
5. **Profile** – account, preferences, settings, followed ministers and personal contribution management, including **My Uploads**.

**Upload is not a primary bottom-navigation destination.** All registered users can upload, but the workflow is entered through Profile → My Uploads → Upload. This keeps the primary navigation focused on listening and discovery while making contribution tools easy to find. The upload flow itself remains a first-class feature with resumable progress and submission status.

Use independent navigation stacks for the five destinations where supported by the chosen router. Switching tabs must preserve each tab's route, scroll position and relevant UI state. Re-selecting the active tab may return to its root or scroll to top only according to a deliberate, consistent interaction rule.

### 5.2.0 Prefetch and empty-tab auto-hide
On app start, prefetch the first page of **every** destination in parallel (Home timeline,
Search categories, Library playlists/likes/history, Ministers directory, Profile identity)
into one app-scoped controller. Tabs then open from warm data instead of loading on first
tap, while each screen keeps its own explicit refresh/retry.

**Algorithm (cache-first, single-flight, stale-while-revalidate):** the controller issues
one `Future.wait` for all first pages and shares the same in-flight future with every
caller, so switching tabs cannot start a second request wave. Screens subscribe to the
shared data notifier and render from cache immediately; they do **not** run network loads
in `initState`. Loading/spinner states appear only during the initial warm-up or an
explicit refresh with no cached data. Category filtering and minister search are applied
locally over the cached first page, avoiding per-tap requests. Manual refresh reuses the
single-flight guard and repaints from the new snapshot. This is what keeps tab switches
spin-free; a per-tab `initState` fetch would reintroduce the spinner. Each prefetched
endpoint is fault-isolated: one failing request falls back to empty for that destination
only and must never blank the other tabs. The shell also supports swipe left/right between
**visible** destinations without reloading the target. The bottom bar hides any
destination whose prefetched content is empty — Home with no timeline, Search with no
categories, Library with no playlists/likes/history/downloads, Ministers with no people.
Profile is always present (account/settings must remain reachable) and Search is retained
as a fallback so the iOS tab bar keeps at least two items. The visible-tab list is derived
from prefetch state and maps back to the correct branch index so navigation stacks stay
correct. Manual refresh on a screen can repopulate a previously hidden tab.

### 5.2.0.1 Infinite feed, per-tab scroll restoration, and accent propagation
Home category tabs are lazy and independent: switching a tab never reloads it. Each tab
keeps its own items, next page, `has_more` flag and scroll offset (via a shared
`PageStorageBucket`), so returning to a tab restores the exact position without a spin
state. Only scrolling near the bottom fetches the next page (server `paginate` with
`has_more`; results are deduplicated by `type:id`). Each feed card derives a stable accent
from its item id with a curated palette — never random per rebuild — and passes that colour
via navigation `extra` into media, post, devotional and event detail screens, which tint
their app bars. The reusable app bar (`CurvedSliverAppBar`) is pinned, has an optional tab
row, and curves only the bottom-left corner (28dp by default).

A persistent mini-player sits directly above the bottom navigation whenever there is an active or resumable playback session. It is global, not owned by an individual tab. It shows artwork, title, minister/artist, play/pause and a compact progress indicator; tapping its main area opens the full-screen player. A queue affordance may be included if it remains uncluttered. It must respect safe areas and never cover scrollable content.

The full-screen Now Playing experience is a separate, immersive route/surface, not a sixth bottom-navigation destination. It opens from the mini-player or a media item and returns to the previously visible route when minimised. The bottom navigation is not shown over the immersive player unless a platform-specific usability test establishes a strong reason to do so.

### 5.2.1 Destination responsibilities

- **Home:** editorial and personalised sections, featured event/content, continue listening, recommended songs/videos/playlists, popular ministers and upcoming events. Sections should be data-driven and may be hidden when empty.
- **Search:** one global search field with category filters (All, Songs, Lyrics, Videos, Ministers, Events, Organisations and optional Locations). Lyric/transcript matches show an excerpt and timestamp; selecting a timestamped match opens the media and seeks to that point.
- **Library:** Playlists, Downloads, Liked and History. Playlist detail is a nested route with cover, title, description, track count, play/shuffle/download actions and an ordered track list.
- **Ministers:** directory with search, featured/recent/popular groupings and relevant role filters. A minister profile contains About, Songs, Videos and Events sections/tabs, plus follow and share actions.
- **Profile:** account identity and edit profile; My Activity (playlists, downloads, liked items, history, followed ministers); My Uploads (drafts, processing, pending review, approved and rejected submissions); Preferences and Settings. Do not expose administrative controls here unless the authenticated user has the relevant server-granted permission.

### 5.2.2 Secondary navigation and contextual surfaces

Use nested routes for substantial destinations (playlist detail, minister profile, event detail, upload editor and settings categories). Use bottom sheets for short contextual tasks such as quality selection, add-to-playlist, queue, sort/filter and track actions. Do not put complex multi-step forms in oversized bottom sheets.

Quality selection, audio/video switching, lyrics options, queue, download and share are contextual player actions, not top-level navigation destinations. Settings are reached from Profile. Upload management is reached from Profile. These choices keep the five-tab navigation stable as the product grows.

### 5.2.3 Global player surface

The full player should support:
- A **lyrics-first default presentation**: lyrics occupy the main content area; artwork supplies atmosphere and identity rather than dominating the screen.
- Song title, minister/artist, and relevant event/album context in a compact header.
- Previous, play/pause, next, seek, shuffle and repeat controls.
- Synchronized lyrics when timestamps exist, with previous/current/upcoming lines visible.
- Unsynchronized lyrics, partial lyrics, unavailable-lyrics and transcript states.
- Audio/video presentation switching when both assets exist.
- Quality selection appropriate to the active media type.
- Queue, like, add to playlist, download and share actions.
- Buffering, offline, recoverable error and unavailable-rendition states.

For synchronized lyrics, automatically keep the active line in view during normal playback. If the user manually scrolls, temporarily suspend automatic scrolling and show a clear “Back to current lyric” affordance. Tapping a timestamped line seeks to its timestamp. Seeking, mode switching and quality changes must keep the lyric timeline aligned with the media timeline. Do not represent machine-generated speech transcription as verified song lyrics; label transcript and lyric sources distinctly.

## 5.3 Design source of truth and Figma-to-Flutter integration

> **Design language:** `docs/architecture/design-language.md` is the canonical
> written identity: one-sided rounded overlapping borders (80dp bottom-left scoop,
> 40pt cascade), collapsing slivers that remain as pinned app bars, and contextual
> rounded bottom sheets. Now Playing uses a collapsing 16:9 hero, sheet-shaped
> Lyrics/Comments tabs, a 12dp-bordered artist avatar, add-to-playlist/like/download
> title actions, a pull-down queue peek and a full-list route.

Treat the approved Figma file as the visual source of truth and Flutter as the production implementation. Do not ask OpenCode to invent a new visual design from prose when an approved frame/component exists. Do not treat a screenshot as a complete specification: inspect the underlying frame, component variants, variables, constraints and prototype interactions.

### 5.3.1 Figma file organisation

Organise the design file into clearly named pages (the exact names may vary, but responsibilities should remain distinct):

- Foundations: colour variables, typography, spacing, radii, elevation, icon rules and responsive rules.
- Components: buttons, inputs, chips, cards, artwork, navigation, mini-player, playback controls, lyric rows and bottom sheets.
- Main navigation: Home, Search, Library, Ministers and Profile.
- Playback: mini-player, lyrics-first Now Playing, audio mode, video mode, quality selection, queue and playback states.
- Catalogue/content: minister profiles, playlist details, event details and media details.
- Contributions: My Uploads, upload progress, metadata editor and submission states.
- Prototypes: important navigation and playback flows.

Use Figma components and variants for repeated patterns. Use Auto Layout and constraints so frames describe resizing behaviour instead of relying on absolute positioning. Use variables for shared design tokens. Name frames and layers meaningfully; avoid generic names such as “Frame 123”.

### 5.3.2 Design tokens and Flutter mapping

Create a documented mapping from Figma variables to Flutter theme tokens. At minimum map:
- Semantic colours (background, surface, elevated surface, primary/secondary accent, text, divider, success, warning and error).
- Typography styles (display, screen title, section title, body, metadata, button and lyrics tiers).
- Spacing scale.
- Corner radii.
- Elevation/shadow treatments.
- Icon sizes and stroke/fill conventions.
- Motion durations and easing where these are part of the system.

Implement these centrally in Flutter (for example `ThemeExtension`, `ColorScheme`, typography and app-specific token classes). Avoid scattering raw hex values, arbitrary padding and one-off radii throughout screen widgets. Figma values are design inputs, but translate them into responsive logical Flutter dimensions; do not blindly assume every Figma pixel value should be hard-coded as a device-independent layout constraint.

### 5.3.3 Figma component-to-Flutter mapping

Maintain a `design/component-mapping.md` file mapping important Figma components and variants to Flutter widgets. Examples:

| Figma component | Flutter implementation |
|---|---|
| Song card variants | `SongCard` with explicit presentation variant |
| Minister card | `MinisterCard` |
| Playlist card | `PlaylistCard` |
| Event card | `EventCard` |
| Artwork image | `ArtworkImage` with loading/error/fallback states |
| Mini-player | Global `MiniPlayer` |
| Lyrics line | `LyricLineTile` / `LyricsView` |
| Search field/filter chip | `AppSearchField` / `SearchFilterChip` |
| Quality selector | `QualitySelectorSheet` |
| Bottom navigation | `AppBottomNavigation` |

Not every Figma layer should become a widget. Build reusable widgets for repeated visual patterns or meaningful behaviour; implement simple decoration with native Flutter primitives. Prefer a small set of flexible, well-tested components over a widget for every decorative grouping.

### 5.3.4 Asset handling

Export only genuine assets: logos, photography, illustrations, complex decorative artwork and icons that cannot be represented cleanly with the chosen icon system. Prefer SVG for scalable vector artwork where supported, and appropriately compressed raster formats (such as WebP) for photographic assets. Do not export simple rectangles, text, dividers, buttons or basic shapes as images. Keep asset names stable and descriptive, and centralise asset references.

### 5.3.5 Figma inspection workflow for OpenCode

If a Figma MCP integration is configured and authorised, use it to inspect the relevant file, page, frame, component properties and assets. If it is not available, use Figma Dev Mode, exported assets and documented frame references supplied by the developer. Never assume MCP access exists, and never fabricate design measurements or component properties.

For each implementation task, OpenCode should:
1. Read `design/figma-reference.md` and the relevant design-system documents.
2. Inspect only the relevant Figma frames/components and note the frame name or URL/reference used.
3. Identify reusable components and existing Flutter equivalents before creating new ones.
4. Implement the screen using the existing app architecture and theme tokens.
5. Record any design ambiguity rather than silently inventing a different interaction.
6. Run the screen on an emulator/device at the target viewport and capture a screenshot.
7. Compare the implementation with the Figma reference; correct composition, spacing, typography, image crop, safe areas and component states.
8. Report remaining deviations and why they are intentional or unresolved.

Do not paste generated Figma code wholesale into the production app. Generated code may be used as a temporary layout reference, but must be refactored into the project's component, state-management, routing and accessibility conventions.

### 5.3.6 Visual validation and responsive implementation

Maintain `design/visual-validation.md` with the reference frame, target device/viewport, expected states and known responsive differences. Compare screenshots at matching viewport dimensions and system text scale. Validate at least a compact iPhone-sized viewport and a representative Android viewport, plus larger devices where supported.

Check:
- Safe areas and system bars.
- Overall hierarchy and alignment.
- Spacing and component dimensions.
- Font family, size, weight, line height and truncation.
- Image aspect ratio and crop.
- Scroll behaviour and sticky elements.
- Mini-player/bottom-navigation coexistence.
- Loading, empty, error, offline and selected states.
- Accessibility text scaling and touch targets.

A screen is not complete merely because it contains the same elements as the Figma frame. It must reproduce the intended visual hierarchy and interaction behaviour while adapting appropriately to different device sizes.

### 5.3.7 Required design documentation

Keep these project documents current:

```text
design/
  figma-reference.md       # Figma file, pages, frame links and ownership
  design-tokens.md         # Figma variable to Flutter token mapping
  component-mapping.md     # Figma component/variant to Flutter widget mapping
  interaction-states.md    # States and flows not obvious from static frames
  visual-validation.md    # Screenshot comparison process and known deviations
```

The Figma file should evolve alongside Flutter. Changes to shared components or tokens should be reflected in both places, and implementation should not introduce local visual exceptions without documenting why.

## 5.4 Global playback architecture

Create a single app-level playback service, not one player per screen.

Suggested Dart contracts:

```dart
enum PlaybackMode { audio, video }

enum QualityPreset { auto, high, standard, low, minimal }

class MediaPlaybackItem {
  final String mediaId;
  final String title;
  final List<String> artistNames;
  final String artworkUrl;
  final bool hasAudio;
  final bool hasVideo;
}

class PlaybackSnapshot {
  final String? mediaId;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final bool isPlaying;
  final bool isBuffering;
  final PlaybackMode mode;
  final QualityPreset quality;
  final Object? error;
}

abstract interface class UnifiedMediaPlayer {
  Future<void> load(MediaPlaybackItem item, {Duration initialPosition});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setMode(PlaybackMode mode);
  Future<void> setQuality(QualityPreset quality);
  Future<void> setVolume(double volume);
  Future<void> setSpeed(double speed);
  Future<void> dispose();

  Stream<PlaybackSnapshot> get playbackStream;
}
```

Production implementation can compose:
- `JustAudioEngine` for audio-only playback.
- `NativeUnifiedEngine` for a shared native audio/video session.
- `OfflineEngine` or local-source support for downloaded assets.

The controller owns queue and user-facing state. The engine owns native playback. UI subscribes to a single state stream.

### Playback invariants

- Exactly one active playback session per app.
- Screen disposal must not dispose the global player.
- Changing mode must preserve media ID, position, play/pause state, queue and playback speed.
- Changing quality must preserve the same invariants.
- A user-initiated pause must not be mistaken for an interruption.
- Audio focus, phone calls, headphones unplugged, Bluetooth changes and route changes must be handled.
- Playback errors must expose retry/fallback actions.
- If a video is unavailable offline but audio is downloaded, audio-only playback remains available.
- When switching video to audio, hide/detach video output rather than stopping the shared native player whenever the native implementation supports it.

### Quality mapping

Server renditions should have stable identifiers and metadata:

```json
{
  "id": "audio-64",
  "kind": "audio",
  "bitrate": 64000,
  "codec": "aac",
  "playlist": "..."
}
```

Flutter quality presets map to available renditions, not hard-coded assumptions. `auto` delegates to adaptive selection. `minimal` should prefer a low-bitrate audio rendition and should not download video segments.

Manual rendition selection must use native track-selection APIs where possible:
- Android: Media3 track selection / TrackSelectionParameters.
- iOS: AVPlayer media selection and/or preferred peak bitrate controls, according to the packaging model.

Do not implement quality switching by tearing down the player and reopening a new URL unless no alternative exists. If a fallback URL switch is required, capture state, transition carefully, seek and resume, then test for audible gaps and position drift.

## 5.5 Lyrics and transcript experience

The transcript is timestamped content, not merely a text description.

Mobile requirements:
- Display transcript segments in a scrollable panel.
- Highlight the active segment based on playback position.
- Tap a segment to seek to its start timestamp.
- Search result deep links open the player at the matching timestamp.
- Support word-level timing when available, but gracefully fall back to segment timing.
- Support transcript language labels and future multiple transcript tracks.
- Do not claim machine-generated lyrics are authoritative; show correction/report options where appropriate.

Use efficient active-segment lookup (binary search over ordered segment start times) rather than scanning every segment on every playback tick.

## 5.6 Search UX

Global search should provide:
- Debounced query input.
- Recent searches stored locally.
- Search suggestions.
- Tabs/filters for All, Songs/Media, Lyrics, Artists, Events, Organisations and Locations.
- Highlighted matching text.
- Match type and timestamp.
- Result actions: play, open entity, add to playlist.
- Empty, offline and error states.

For lyric/transcript matches, show a short matching excerpt and timestamp. On selection, navigate to the player and seek to the timestamp.

Do not send every keystroke to the server. Debounce and cancel obsolete requests.

## 5.7 Upload UX

The upload workflow must be resilient to app backgrounding and unstable connectivity.

Screens/states:
1. Select file from device.
2. Show file details and validation.
3. Request upload session from Laravel.
4. Upload directly to private object storage using short-lived signed multipart/presigned URLs.
5. Persist upload task state locally.
6. Resume failed/interrupted parts where supported.
7. Notify Laravel when upload is complete.
8. Display processing progress/status.
9. Open generated draft when processing is complete.
10. Edit metadata and submit for review.

Do not route large file bytes through ordinary Laravel request handlers. Laravel authorises and orchestrates uploads; object storage receives the bytes.

Upload requirements:
- File size/type/duration limits are server-configured.
- Validate file signature and probe content server-side; never trust extension or client MIME type.
- Use checksums/ETags where supported.
- Use resumable multipart uploads.
- Show upload progress, pause/cancel/retry.
- Keep a local task record so app restart does not lose the workflow.
- Never make uploaded originals public.
- Do not allow the client to set approval state.

**Implementation note (2026-12-12):** the mobile uploader streams file ranges
directly to short-lived signed part URLs (bounded concurrency, persisted tasks,
reconcile-on-resume, pause/cancel). The local development object adapter serves
the same signed PUT/GET contract from the filesystem; production uses the S3
adapter. Upload completion verifies declared size and SHA-256 checksum
idempotently; bytes never pass through ordinary Laravel API handlers.

## 5.8 Draft editing and entity matching UX

After processing, present an editable draft with extracted information and provenance.

Fields may include:
- Title and description.
- Media type and language.
- Artists/performers.
- Album.
- Event.
- Organisation/ministry/label.
- Venue and location.
- Recording date.
- Genre/tags.
- Contributors and roles.
- Transcript corrections.

For every suggested entity:
- Show whether it matched an existing catalogue record.
- Show likely duplicates.
- Allow selection of an existing entity.
- Allow proposing a new entity where permitted.
- Avoid silently creating duplicate canonical entities.
- Let the user mark a field as unknown.
- Preserve the extracted value and user-edited value separately.

Submission statuses shown to uploader:
- Uploading.
- Processing.
- Draft ready.
- Awaiting submission.
- Pending review.
- Needs revision.
- Approved/published.
- Rejected.
- Processing failed.

A revision request should show the administrator's reason and allow resubmission without re-uploading the file.

## 5.9 Offline-first behaviour

Use Drift/SQLite for:
- Download records.
- Download queue.
- Playlist snapshots.
- Recently played history.
- Cached catalogue metadata.
- User preferences.
- Pending upload tasks.
- Pending local interactions where safe.

Do not cache authentication secrets in SQLite. Use secure storage.

Offline behaviour:
- Downloaded media plays without network.
- Cached playlists show metadata even offline.
- A playlist can be partially available; clearly distinguish downloaded and unavailable items.
- Pending user actions can be queued for later sync only when conflict semantics are clear.
- Downloads have explicit storage usage, delete and retry controls.
- Support Wi-Fi-only downloads.
- Avoid unbounded cache growth; implement LRU/size/age policies for temporary cache.
- Explicit downloads must not be deleted by automatic cache eviction.

Offline HLS:
- Android: Media3 DownloadManager/DownloadService.
- iOS: AVAssetDownloadURLSession / AVFoundation offline HLS.
- Store downloaded asset metadata and local playback references in SQLite.
- Test app termination, reboot, low storage and expired authorisation behaviour.
- Confirm rights/licensing allow offline downloads.

## 5.10 Data saver and network awareness

Provide:
- Auto quality.
- High, Standard, Low and Minimal presets.
- Audio-only preference.
- Wi-Fi-only downloads.
- Disable autoplay.
- Disable video previews on mobile data.
- Restrict image sizes.
- Limit prefetching.
- Optional download quality defaults.

Network state should influence defaults, not override explicit user choice without notice. Provide a visible quality indicator and let the user manually change quality.

## 5.11 Accessibility and visual quality

- Support text scaling and screen readers.
- Provide semantic labels for player controls.
- Ensure minimum touch target sizes.
- Avoid colour-only status indicators.
- Support light/dark themes.
- Handle small phones and tablets.
- Use skeletons sparingly; prefer clear loading states.
- Preserve scroll and tab state when navigating.
- Provide reduced-motion-friendly transitions.
- Ensure player controls remain usable with system font scaling.

---

# 6. Backend: Laravel modular monolith

## 6.1 Laravel domains

Organise business logic by domain, not only by technical layer.

Suggested modules:
- Identity: users, sessions, roles, permissions.
- Catalogue: artists, organisations, events, venues, locations, albums, genres.
- Media: media entities, assets, uploads, manifests.
- Editorial: submissions, reviews, revisions, approvals.
- Transcription: transcripts, segments, extraction provenance.
- Discovery: search, feed, recommendations.
- Playback: authorisation, playback sessions, telemetry.
- Library: playlists, likes, follows, history.
- Downloads: entitlements and offline asset metadata.
- Administration: audit logs and system configuration.

Use Laravel Form Requests for validation, API Resources for output, Policies for authorization and domain services/actions for multi-step business operations.

## 6.2 Authentication and authorization

Use Laravel Sanctum for mobile token authentication. Use secure token storage on Flutter. Implement token revocation and device/session management.

Use Spatie Laravel Permission for roles and permissions, plus Laravel Policies for record-level decisions.

Initial roles:
- user
- admin
- super_admin

Important rules:
- Public APIs only return approved/published content.
- A user can access only their own drafts and submissions.
- Admin access is checked server-side.
- Admins cannot approve their own uploads.
- Only Super Admin can assign/revoke admin and super_admin roles.
- Do not permit removal/demotion of the final active Super Admin.
- Every privileged action is audited.
- Protect admin endpoints with rate limits and stronger authentication requirements where possible.

## 6.3 Upload protocol

Recommended flow:

1. `POST /api/v1/uploads` creates an upload record and returns upload instructions.
2. Laravel checks user quota, type and size policy.
3. Laravel creates a private object-storage multipart upload or signed upload URLs.
4. Flutter uploads directly to object storage.
5. `POST /api/v1/uploads/{id}/complete` verifies completion.
6. Laravel enqueues media probing and processing.
7. Worker verifies the object and computes trusted technical metadata.
8. Processing creates a submission draft.
9. User edits and submits it for review.

Use idempotency keys for upload creation/completion. Store object keys server-side. Do not accept arbitrary storage keys from clients.

## 6.3.1 Resumable upload protocol details

Treat an upload as a durable server-side session, not a single HTTP request.

Recommended upload-session fields:
- upload_id (ULID/UUID), owner_id, intended media type, original filename, declared MIME type, declared size, expected checksum when supplied.
- storage provider/disk, private object key, multipart upload ID, part size, completed part numbers and ETags (or provider-equivalent identifiers).
- state, expiry, created_at, completed_at, last_activity_at, failure_code and failure_message.

Protocol requirements:
1. Laravel validates account status, quotas, allowed media types, size/duration policy and upload concurrency before creating a session.
2. Laravel generates an opaque object key. Never derive a trusted storage key directly from a user filename.
3. Flutter requests signed part URLs in bounded batches and uploads parts directly to storage. Signed URLs must be short-lived and scoped to the intended object/part/method.
4. Flutter persists the upload ID, local file reference, part size, completed parts and retry state in Drift. Protect local references and handle revoked file permissions.
5. On app restart, Flutter asks Laravel for authoritative multipart state and reconciles it with locally recorded parts before resuming.
6. Completion is idempotent. Laravel validates the submitted part list against provider state, completes the multipart upload, then verifies object existence, size and checksum where supported.
7. Incomplete sessions expire and are aborted by a scheduled cleanup job. Cleanup must not delete completed originals or objects currently referenced by an active processing job.
8. Apply per-user quotas, concurrent-upload limits, maximum duration and rate limits. Record audit events for creation, completion, cancellation and rejection.

Do not assume S3 ETags are always a whole-file MD5 checksum; multipart ETag semantics differ by provider. Prefer an explicit checksum mechanism supported by the chosen storage provider.

## 6.3.2 Upload security and validation

- Keep the quarantine/original bucket private and disable public listing/access.
- Treat client MIME type, extension, filename, duration and codec claims as untrusted hints.
- Probe and validate the completed object in an isolated worker before accepting it as processable.
- Defend against decompression bombs, malformed containers, extreme stream counts, excessive duration, oversized dimensions and resource-exhaustion inputs.
- Run FFmpeg/ffprobe with restricted permissions, resource limits, timeouts and no unnecessary network access.
- Do not interpolate user-controlled strings into shell commands; pass arguments as an argument array through a process library.
- Never serve an uploaded original inline from a public origin. Use private authenticated preview access for the owner and authorised reviewers.

## 6.4 API versioning and conventions

Prefix APIs with `/api/v1`.

Use:
- Consistent JSON envelopes.
- Pagination for lists.
- Stable IDs (UUID/ULID recommended).
- ISO-8601 timestamps in UTC.
- Explicit validation errors.
- Rate limits on authentication, search and upload creation.
- Request correlation IDs.
- OpenAPI documentation.

Suggested endpoint groups:

```text
/api/v1/auth/*
/api/v1/me
/api/v1/home
/api/v1/search
/api/v1/media
/api/v1/uploads
/api/v1/submissions
/api/v1/artists
/api/v1/events
/api/v1/organisations
/api/v1/venues
/api/v1/locations
/api/v1/playlists
/api/v1/library
/api/v1/playback
/api/v1/downloads
/api/v1/admin/reviews
/api/v1/admin/users
/api/v1/admin/roles
```

Representative endpoints:

```text
POST   /uploads
POST   /uploads/{upload}/complete
GET    /submissions
GET    /submissions/{submission}
PATCH  /submissions/{submission}
POST   /submissions/{submission}/submit
POST   /submissions/{submission}/withdraw

GET    /search?q=
GET    /media/{media}
GET    /media/{media}/playback
GET    /media/{media}/transcript

GET    /admin/reviews
POST   /admin/submissions/{submission}/approve
POST   /admin/submissions/{submission}/reject
POST   /admin/submissions/{submission}/request-revision

POST   /admin/users/{user}/roles/admin
DELETE /admin/users/{user}/roles/admin
```

Use explicit action endpoints for workflow transitions rather than allowing clients to PATCH arbitrary status values.

---

# 7. Data model

Use PostgreSQL with UUID/ULID primary keys. Use foreign keys, unique constraints and indexes deliberately.

## 7.1 Identity and permissions

- `users`
- `roles`
- `permissions`
- Spatie pivot tables
- `personal_access_tokens`
- `admin_audit_logs`

Audit fields should include actor, action, target type/id, before/after JSON, reason, request ID and timestamp. Avoid storing secrets or unnecessary personal data in audit JSON.

## 7.2 Catalogue

- `artists`
- `organisations`
- `events`
- `venues`
- `locations`
- `albums`
- `genres`
- `contributors`

Use pivot tables for many-to-many relationships:
- `media_artists` with contribution role and display order.
- `media_events`.
- `media_organisations`.
- `media_genres`.
- `album_media`.
- `event_organisations`.
- `event_artists`.

Locations should support hierarchy and PostGIS coordinates where appropriate. Store precision and source of location data; do not infer exact coordinates from vague transcription.

## 7.3 Media

`media` is the canonical logical content record:
- id
- title
- description
- media_type
- duration_ms
- primary_language
- publication_status
- owner_id
- published_at
- created_at / updated_at

`media_assets` stores physical representations:
- id
- media_id
- asset_type (original, audio_rendition, video_rendition, thumbnail, waveform, subtitle, manifest)
- storage_disk
- object_key
- mime_type
- codec
- width / height
- bitrate
- size_bytes
- duration_ms
- checksum
- status
- created_at

`media` must not store a single hard-coded playback URL. Playback manifests and asset access are resolved through the playback service.

## 7.4 Submissions and workflow

- `media_submissions`
- `submission_metadata`
- `submission_reviews`
- `submission_revision_requests`
- `metadata_extractions`
- `submission_entity_candidates`

A submission should retain:
- uploader
- processing status
- editorial status
- metadata snapshot
- linked canonical entities
- version number
- submitted_at
- reviewed_by
- reviewed_at
- rejection/revision reason

Use explicit state transitions and a transaction for each transition. Keep review history immutable. A published media record should not be silently overwritten by a later draft; use revision/version records for changes to published metadata.

## 7.5 Transcripts, lyrics and alignment data

Treat transcripts as versioned, timestamped derivatives of a media item. Do not put a full long-form transcript in a single `media` column.

Recommended tables:
- `transcripts`: media_id, language, source_type (machine, uploader, administrator, imported), model_name, model_version, status, version_number, is_current, created_by, created_at, verified_at.
- `transcript_segments`: transcript_id, sequence, start_ms, end_ms, text, optional speaker_id, confidence, segment_type (speech, sung_lyric, unknown).
- Optional `transcript_words`: segment_id, sequence, start_ms, end_ms, text, confidence.
- `transcript_jobs`: media_id, source_asset_id, model/configuration, status, progress, attempts, started_at, completed_at, error_code and safe diagnostic details.
- Optional `transcript_edits` or immutable transcript versions to preserve who changed what and when.

Validation rules:
- `start_ms >= 0`, `end_ms > start_ms`, and segment times must not exceed the media duration beyond a documented tolerance.
- Preserve sequence order; allow small overlaps only where the transcription/alignment format requires them and document the rule.
- Store timestamps as integer milliseconds relative to the canonical media timeline.
- Preserve raw machine output separately from corrected/verified text. Never overwrite the machine result when a user edits a transcript.
- Store language, model provenance, processing configuration and confidence when available.
- Distinguish spoken transcript from song lyrics and label machine-generated/unverified content in the UI. A speech model's output is not automatically an authoritative lyric sheet.
- Support segment-level timing first. Store word-level timing only when produced or aligned; do not require it for every recording.
- Keep transcript revisions so search indexes can be rebuilt and changes audited.

For long recordings, retrieve transcript segments in bounded ranges around the playback position rather than returning an unbounded transcript payload. Cache the active transcript window on-device for smooth lyric scrolling and offline use when permitted.

## 7.6 User library and activity

- `playlists`
- `playlist_items`
- `likes`
- `follows`
- `playback_history`
- `user_activity`
- `download_entitlements` or `download_records` as needed

Do not record every playback position update as a high-volume relational write. Batch or throttle progress updates and retain meaningful milestones.

---

# 8. Media ingestion, processing and transcription pipeline

## 8.1 Processing architecture and invariants

Laravel coordinates processing; it must not perform long-running transcoding or transcription inside a web request. Use Redis/Horizon for orchestration and separate worker services/queues for probing, FFmpeg, transcription/alignment and metadata extraction. Workers should read/write objects through the storage abstraction and update durable job state in PostgreSQL.

Core invariants:
- The original upload is immutable, private and retained according to policy.
- A media item is one logical catalogue entity with multiple versioned physical assets and text derivatives.
- Processing status and editorial/publication status are separate state machines.
- Every processing stage is idempotent and independently retryable.
- A failure in transcription must not invalidate successful encoding; a failed rendition must not force successful renditions to be regenerated.
- Only validated, approved and published media can enter public playback/search.
- Every asset records its source asset and processing/packaging version so outputs can be regenerated deterministically.

Recommended processing state (per stage and aggregate): `queued`, `running`, `succeeded`, `retryable_failed`, `permanent_failed`, `cancelled`. Store attempt count, timestamps, worker version, error category and correlation ID. Do not overload editorial statuses such as `pending_review` to represent technical processing.

## 8.2 End-to-end ingestion flow

```text
Upload session created
  -> Flutter uploads parts directly to private object storage
  -> Laravel verifies multipart completion, object size and checksum
  -> Quarantine/original asset recorded
  -> ProbeMedia job (ffprobe)
  -> Validate streams, duration, dimensions, codecs and policy
  -> Fan out independent jobs:
       -> Generate thumbnails/poster and optional waveform
       -> Extract normalized audio for transcription
       -> Generate audio-only streaming renditions
       -> Generate video renditions (for video source)
  -> Package HLS manifests and segments
  -> Transcribe speech/vocal content
  -> Optional transcript correction/forced alignment
  -> Extract metadata/entity candidates
  -> Persist editable submission draft
  -> Mark technical processing ready when required outputs succeed
  -> Notify uploader; uploader edits metadata/transcript and submits
  -> Admin review and approval
  -> Publish catalogue record and enqueue search indexing
```

Use a dependency graph rather than a single monolithic job. The draft can be created when enough useful metadata exists, but its status must communicate which derivatives are still processing. Define which outputs are mandatory for publication (for example, at least one playable rendition and required safety checks) and which are optional (for example, waveform or transcript). Do not block an otherwise valid upload forever because an optional derivative failed.

## 8.3 ffprobe inspection and validation

Run ffprobe against the completed object in an isolated worker. Capture:
- Container and stream count.
- Audio/video/subtitle streams and their indices.
- Duration and start time.
- Video codec/profile, dimensions, pixel format, frame rate and rotation/display matrix.
- Audio codec/profile, sample rate, channel layout and bitrate.
- File size, detected format and relevant metadata tags.

Normalize technical metadata into structured columns/JSON while retaining the raw probe output as a versioned diagnostic artifact where appropriate. Reject or quarantine malformed, unsupported or policy-violating files. Do not trust client-provided duration or codec information. Account for variable-frame-rate media and non-zero stream start times when creating the canonical timeline.

## 8.4 Audio extraction and normalization for transcription

For video uploads, select the intended audio stream explicitly (or ask for user/admin selection if multiple commentary/language tracks exist). Extract a transcription working copy, commonly mono 16 kHz PCM for Whisper-family models, while preserving the original audio stream for playback. This normalized file is a processing derivative, not the user-facing high-quality audio rendition.

For multi-hour recordings, split work into bounded chunks with overlap to avoid memory spikes and missed words at chunk boundaries. Keep each chunk's offset relative to the original media timeline. Merge results by converting chunk-relative timestamps back to canonical media milliseconds, deduplicating overlap text carefully and preserving segment order. Record the selected source audio stream and extraction settings.

## 8.5 FFmpeg rendition generation and HLS packaging

Use FFmpeg for extraction, thumbnails, audio/video encoding and HLS packaging. Generate renditions based on source properties and product policy; never upscale a low-resolution source merely to claim a higher quality. Keep encoding profiles configurable and versioned rather than scattering bitrate/resolution constants through code.

Initial candidate profiles (validate with device tests and storage/egress benchmarks):
- Audio: high, standard, low and optional minimal/data-saver profile.
- Video: source-appropriate 1080p, 720p, 480p and 360p profiles.
- Generate only profiles supported by the source and justified by product policy.

HLS requirements:
- Master manifest references available variants/renditions.
- Audio-only playback is generated for video uploads.
- Video and audio renditions use a common canonical timeline, aligned timestamps and compatible segment boundaries.
- Prefer shared audio rendition groups for video variants where the packaging/player combination supports it, avoiding unnecessary duplication of audio in every video rendition.
- Use stable, versioned asset/object keys; never overwrite an actively served package in place.
- Validate manifest references, segment existence, codecs, durations and segment continuity before marking a package ready.
- Evaluate MPEG-TS versus fMP4/CMAF HLS with Media3 and AVPlayer on target OS versions; choose based on real-device compatibility, not assumption.
- Segment duration and keyframe alignment must be tested for startup latency, seeking and audio/video mode switching.

Store the master manifest, variant playlists, segments, codec/bitrate/resolution metadata, package version, source asset ID and checksums in `media_assets`/related rendition tables. Do not store a single permanent playback URL on `media`.

## 8.6 Transcription pipeline

Start by benchmarking self-hosted `faster-whisper`; evaluate `whisper.cpp` as an alternative for deployment constraints and hardware targets. Keep transcription behind a worker/service interface so the model can be replaced without changing Laravel domain logic.

Pipeline:
1. Select the correct audio stream and extract normalized audio.
2. Optionally run voice activity detection/chunking for long recordings.
3. Detect or apply a selected language; retain the detected language and confidence where available.
4. Run speech recognition and capture segment timestamps, text and available confidence/provenance fields.
5. Convert chunk-relative timestamps to the original media timeline.
6. Validate and persist raw machine transcript as a new immutable transcript version.
7. Mark it as machine-generated draft; do not label it verified lyrics.
8. Expose it in the uploader's private draft editor for correction.
9. On correction, create a new transcript version and optionally run forced alignment against corrected text to estimate line/word timings.
10. Rebuild affected transcript search documents only after the relevant version is accepted/published.

Benchmark a representative corpus before selecting model size/quantization or purchasing GPU capacity. Include Nigerian English/accent variation, Pidgin English and product-relevant Nigerian languages, sermons, prayers, noisy live events, choir recordings and studio songs. Measure word error rate where reference transcripts exist, language identification, processing time per audio hour, memory/GPU use and failure rate. Speech recognition of sung vocals is materially less reliable than ordinary speech; treat song lyrics as editable candidates and support manual/imported lyrics. Forced alignment estimates timing for supplied/corrected text; it does not itself prove the words are correct.

Keep model name/version, language, configuration, source audio asset, processing timestamps, warnings and transcript revision. Retry transcription independently from encoding. Provide admin tools to retry failed jobs and inspect safe diagnostics without exposing private originals.

## 8.7 Metadata extraction and draft creation

Use ffprobe tags and deterministic rules first. Use transcript text to suggest (not silently assert) titles, speakers, event names, organisations and locations. Associate candidate entities with confidence/provenance and require uploader confirmation for ambiguous matches. Do not infer precise geographic coordinates from vague speech. The draft editor must distinguish source metadata, machine suggestions and user-confirmed values.

## 8.8 Processing observability and cleanup

Track per-stage queue wait, processing duration, attempt count, success/failure, bytes read/written, CPU/GPU/memory, generated asset sizes and media duration. Alert on stuck jobs, repeated failures, queue growth and storage exhaustion. Use correlation IDs across Laravel, Redis jobs and worker logs.

Temporary working files must be isolated per job and removed after successful completion or expiry. Cleanup must respect active retries and retention/legal-hold rules. Originals and published derivatives must never be removed by generic temporary-file cleanup. Provide a reprocessing command that creates a new package/transcript version while keeping the currently published version available until the replacement is validated.

# 9. Editorial workflow and moderation

## 9.1 State machine

Recommended submission states:

```text
DRAFT
  -> UPLOADING
  -> PROCESSING
  -> AWAITING_DETAILS
  -> READY_FOR_SUBMISSION
  -> PENDING_APPROVAL
       -> APPROVED
       -> REJECTED
       -> NEEDS_REVISION
              -> READY_FOR_SUBMISSION
              -> PENDING_APPROVAL
```

Keep processing state separate from editorial state. A submission can be technically processed but still be a draft. Do not overload one `status` column with both concerns.

## 9.2 Admin review screen

Admin review should show:
- Media preview/player.
- Transcript and timestamp navigation.
- Original filename and technical probe details.
- Extracted metadata and confidence/provenance.
- Selected existing entities and candidate duplicates.
- Uploader details and submission history.
- Rights/ownership declarations.
- Previous review decisions.
- Approve, reject and request-revision actions.

Require a reason for rejection and revision requests. Record the administrator and timestamp.

## 9.3 Publication transaction

On approval:
1. Verify reviewer permission.
2. Verify reviewer is not the uploader.
3. Verify required metadata and media assets are ready.
4. Verify rights declaration and moderation checks.
5. Update publication state in a database transaction.
6. Enqueue search indexing and feed updates after commit.
7. Make playback authorisation available.
8. Notify uploader.

Search indexing failure must not roll back a valid approval; retry indexing from an outbox/job. Public endpoints must still check publication state.

## 9.4 Privacy and content safety

- Pending media must not be publicly accessible.
- Use private buckets and short-lived signed access where needed for uploader/admin preview.
- Do not expose predictable object keys.
- Rate-limit uploads and submissions.
- Add reporting/takedown workflow.
- Add copyright/permission declaration at upload.
- Retain evidence of uploader declaration and admin decision.
- Establish retention rules for rejected content and abandoned drafts.
- Scan uploaded files where feasible and validate file signatures.
- Do not execute or serve uploaded files as application content.

---

# 10. Search and discovery

## 10.1 Search architecture and responsibilities

Use self-hosted Meilisearch Community Edition as the initial dedicated search engine. The Community Edition is open-source under MIT and free to self-host, including commercial use; infrastructure, backups, monitoring, upgrades and operational work are still the project's responsibility. Meilisearch Cloud is optional managed hosting, not a requirement. Enterprise-only capabilities must not be assumed in the design. Recheck the edition/licensing matrix before adopting any feature that is not part of Community Edition.

Keep PostgreSQL as the source of truth and Meilisearch as a disposable, rebuildable projection. Search must never become the authoritative store for transcript text, publication state, permissions, playback URLs or catalogue metadata. A lost or corrupted Meilisearch instance must be recoverable by rebuilding indexes from PostgreSQL and approved source records.

Responsibilities:
- PostgreSQL stores canonical media, transcript versions, transcript segments, entities, publication state and editorial history.
- Laravel authenticates and authorises every search request, validates query/filter input, coordinates searches, hydrates canonical records and formats stable API responses.
- Meilisearch performs retrieval, typo-tolerant lexical matching, prefix matching, synonyms and configured ranking over deliberately denormalised search documents.
- Redis/Laravel queues process indexing and deletion jobs asynchronously; do not index large transcript collections in a web request.
- Flutter sends search requests only to Laravel. Do not expose the Meilisearch master key in the app or ship unrestricted server credentials.

Use Laravel Scout as an optional Laravel abstraction where it simplifies model indexing and querying. Scout supports Meilisearch and can keep Eloquent records synchronised through model observers. However, do not blindly attach `Searchable` to every model and let every save become public indexing: this product has editorial visibility, transcript versioning and publication rules that require explicit control. Prefer an application-owned `SearchIndexer`/`SearchService` plus queued outbox jobs for public publication transitions. Scout may still be used behind that boundary for supported simple indexes. Keep Meilisearch-specific calls out of controllers and domain services.

Laravel integration baseline:
- Install `laravel/scout` and the Meilisearch PHP SDK/HTTP dependencies required by the installed Laravel Scout version. Follow the official documentation for the project's actual Laravel version; do not blindly install an old third-party bridge package if the current Scout driver already supports Meilisearch.
- Configure `SCOUT_DRIVER=meilisearch`, `MEILISEARCH_HOST` and a server-side `MEILISEARCH_KEY`; keep the master key in secrets, never in source control or mobile configuration.
- Publish and review `config/scout.php`; configure the Meilisearch index settings explicitly, including searchable, displayed, filterable and sortable attributes as supported by the installed engine version.
- Use Redis-backed queue workers for indexing. Treat Meilisearch indexing as asynchronous: an accepted Laravel job does not mean the document is already searchable. Track task completion/lag where needed.
- Add deployment commands for synchronising index settings and a documented, tested index rebuild command/runbook.

## 10.2 Index model and document design

Create separate indexes for independently searchable catalogue domains, initially:
- `media`: published songs, sermons, videos and recordings with title, description, artist/ministry names and aliases, event, organisation, venue/location, tags, language, publication date and ranking signals.
- `transcript_segments`: one document per searchable transcript segment, not one giant document per full sermon/song. Include stable segment ID, media ID, transcript ID/version, language, segment type (`speech`, `sung_lyric`, `unknown`), text, optional approved search aliases, start/end milliseconds, media title and a small set of display fields needed for snippets.
- `ministers`, `events`, `organisations` and `locations` where separate directory search is useful. Avoid duplicating the entire catalogue graph into every index; denormalise only fields needed for retrieval, filtering, ranking and compact result presentation.

A transcript segment document should conceptually contain:

```json
{
  "id": "segment_102",
  "media_id": "media_45",
  "transcript_id": "transcript_12",
  "transcript_version": 3,
  "text": "The Lord is my shepherd; I shall not want.",
  "search_aliases": ["shepard", "sheperd"],
  "language": "en",
  "segment_type": "sung_lyric",
  "start_ms": 125000,
  "end_ms": 129500,
  "media_title": "The Lord Is My Shepherd",
  "minister_names": ["Example Minister"]
}
```

The example is illustrative; use the project's actual IDs and schema. Keep `start_ms`/`end_ms` as integer milliseconds on the canonical media timeline. Store transcript version/provenance in PostgreSQL; index the version identifiers needed to reject stale search hits. Do not index private object paths, signed URLs, personal user data, moderation notes or private draft text in public indexes.

Configure each index deliberately:
- Set searchable attributes in relevance order (for example title/name before artist/entity fields before transcript text/aliases where appropriate). Test the effect rather than assuming field order alone provides the complete ranking policy.
- Set filterable attributes only for fields actually used by supported filters, such as language, segment type, media ID, event/organisation IDs and publication date.
- Set sortable attributes only for deliberate sorts such as publication date or popularity; do not sort every result by popularity and destroy textual relevance.
- Set displayed attributes to the minimum required by the public API. The API must still hydrate authoritative metadata from PostgreSQL and enforce current publication/visibility policy.
- Configure pagination/result limits and query length limits at the API boundary to prevent expensive or abusive requests.
- Use stable document IDs and deterministic document construction so retries are idempotent.

For transcript search, preserve segment granularity. If the same phrase occurs many times, return separate timestamped occurrences where useful, but deduplicate repeated hits in the UI when they point to adjacent segments from the same media. The result should include an excerpt, media ID, transcript version, segment ID and start/end milliseconds. Tapping a result opens the media and seeks to `start_ms`.

## 10.3 Typo-tolerant, phonetic and partial transcript search

Design for several distinct query failure modes; do not treat all of them as generic fuzzy matching:

1. Typographical errors: `sheperd` for `shepherd`, `worshp` for `worship`.
2. Common spelling/phonetic variants: `halleluya` for `hallelujah`, `shepard` for `shepherd`.
3. Incomplete words/prefixes: `resurrect` while the transcript contains `resurrection`.
4. Missing/extra words: `the lord my shepherd` versus `the Lord is my shepherd`.
5. Speech-recognition errors: a machine transcript may contain a wrong word even when the user typed the intended word correctly.
6. Semantic recall: a user remembers the meaning rather than the exact words; this is a separate later capability, not a synonym for typo tolerance.

Initial release:
- Use Meilisearch's built-in typo tolerance and prefix behaviour for ordinary lexical search. Configure typo tolerance thoughtfully, including minimum word lengths and disabled/exception terms for short or highly sensitive tokens. Do not promise that every query containing multiple misspellings will be recovered.
- Use Meilisearch synonyms for genuine equivalent expressions where broad equivalence is safe and useful. Keep synonym sets curated and version-controlled. Do not use synonyms as a universal spelling-correction mechanism; synonyms can broaden results and change intent.
- Maintain a curated vocabulary/alias dictionary for biblical names, common worship terms, known minister names, church/organisation names, event names and recurring transcription confusions. Store canonical term, language, variant, category, provenance and review status in PostgreSQL. Generate `search_aliases` during indexing; never silently rewrite the canonical transcript text.
- Consider an open-source phonetic encoder such as Double Metaphone for English-language alias generation. Treat it as a recall aid, not proof that two words are equivalent. Scope it by language and token length; avoid indiscriminate phonetic matching for short words and names. Benchmark it against real queries before enabling broadly.
- Support prefix/incomplete-word queries using Meilisearch's normal prefix behaviour. Do not claim arbitrary substring matching. Avoid indexing every character n-gram in v1; it increases index size and false positives. Consider n-grams only if query logs show a real need for mid-word fragment matching.
- Normalise queries conservatively: trim, collapse whitespace, normalise Unicode consistently and handle case/punctuation. Preserve the original query for diagnostics and display. Do not strip meaningful accents/diacritics or transliterate all languages into one form without language-specific tests.
- Search the original query as well as safe dictionary/phonetic alternatives. Do not replace the user's query with one guessed correction before retrieval; a wrong correction must not suppress a valid literal match.
- Return a sensible empty state and optional correction suggestion when confidence is low. Do not automatically claim that a correction is what the user meant.

Nigerian and multilingual coverage:
- Benchmark Nigerian English accents, Nigerian Pidgin, sermons, choir/studio recordings, live-event audio and relevant Nigerian languages selected for the product. Do not assume English phonetic rules work for Igbo, Yoruba, Hausa or code-switched text.
- Keep language metadata per transcript/segment. Use language-specific normalisation, alias dictionaries and phonetic strategies only where evaluated.
- Maintain a correction dictionary for recurrent ASR confusions, proper nouns and religious vocabulary. Allow authorised editors to propose corrections/aliases and require review before global aliases become active.
- Never mutate the raw machine transcript to make search work. Preserve raw machine output, corrected transcript revision and search aliases as distinct data with provenance.

Search quality test examples should include `sheperd` -> `shepherd`, `halleluya` -> `hallelujah`, partial `resurrect` -> `resurrection`, missing-word phrases, multi-typo queries, minister/church names, Pidgin and language-specific examples. Measure precision and recall; inspect false positives as carefully as missed matches.

## 10.4 Laravel search request and result flow

Implement a dedicated application service, for example `GlobalSearchService` and `TranscriptSearchService`; controllers should validate and delegate, not contain Meilisearch SDK calls or ranking logic.

Request flow:
1. Flutter calls `GET /api/v1/search?q=...` or a typed search endpoint with pagination and optional filters.
2. Laravel authenticates the user, validates query length, language/category filters, page size and sort mode, and determines which public catalogue scopes are available.
3. Laravel normalises the query conservatively and prepares the original query plus safe dictionary/phonetic variants.
4. Search the relevant indexes (media, transcript segments, ministers/events/organisations/locations) according to selected scope. Avoid querying every index for every keystroke when the user selected a specific category.
5. Merge and deduplicate results while retaining each engine's relevance evidence. Apply a documented ranking policy: exact title/entity match and exact transcript phrase should outrank approximate typo/alias matches; use popularity/recency as tie-breakers, not as a replacement for textual relevance.
6. Batch-hydrate canonical records from PostgreSQL, preserve Meilisearch hit ordering, discard missing/stale records and re-check publication/visibility policy before returning anything. Search results are untrusted candidate IDs, not authorisation grants.
7. Return a stable API resource with result type, canonical media/entity identifiers, display title, snippet, transcript segment ID/version where relevant, `start_ms`/`end_ms`, language and a clearly labelled match type when available (`exact`, `typo`, `alias`, `prefix`, later `semantic`). Do not return signed playback URLs as permanent search data; the player requests a fresh playback descriptor.
8. Flutter displays grouped/filterable results. A transcript result opens the canonical media page/player and seeks to the exact segment timestamp.

Example transcript result contract:

```json
{
  "type": "transcript_segment",
  "media_id": "media_123",
  "segment_id": "segment_102",
  "transcript_version": 3,
  "title": "The Lord Is My Shepherd",
  "excerpt": "The Lord is my shepherd; I shall not want.",
  "start_ms": 755000,
  "end_ms": 760000,
  "language": "en",
  "match_type": "typo"
}
```

The exact response schema should follow the API's existing naming conventions. Flutter converts milliseconds to the player's duration type without rounding away the seek point.

## 10.5 Index lifecycle, publication safety and consistency

Do not rely solely on an Eloquent observer firing after every save. Publication and transcript-version transitions must explicitly control public indexing.

- On approval/publication, write the database state change and a search outbox event in the same PostgreSQL transaction. A queued worker consumes the outbox and upserts the media/entity/segment documents.
- On rejection, unpublish, takedown, privacy change or deletion, enqueue removal of all affected public documents. This includes every transcript segment for the media and stale transcript versions.
- On transcript correction, index the accepted/current revision only. Keep the previous revision in PostgreSQL for audit/history, but remove its public search documents after the new version is active unless product requirements explicitly call for version history search.
- Use idempotent jobs, stable document IDs and retry/backoff. Record attempts, errors and last successful index version. Do not assume a queued Meilisearch task is immediately searchable; account for asynchronous task completion and indexing lag.
- Use an outbox or equivalent durable change log to avoid the dual-write failure where PostgreSQL commits but the process crashes before scheduling indexing. A periodic reconciliation job should compare eligible database records with indexed document versions and repair drift.
- Public search API must re-check publication/visibility in PostgreSQL even if indexing is intended to contain only public documents. This is defence in depth against stale index entries and delayed deletion.
- Private owner/admin draft search is a separate authorised feature. Do not place private draft content in the public index and rely on a client-supplied filter to hide it. If private search is introduced, design an explicitly isolated index/tenant strategy and enforce ownership/admin scope server-side.
- Rebuild indexes from PostgreSQL using a versioned rebuild process: create a new index, apply settings, bulk-index a consistent snapshot, replay changes since the snapshot, validate counts/sample queries, then switch an index alias/configuration atomically where supported. Keep rollback instructions. Do not clear the live index before a replacement is ready.
- Document retention, backup and restore for Meilisearch configuration/index data, but treat the index itself as rebuildable. Keep synonym dictionaries, custom vocabulary and index settings in version control/database migrations so they can be reconstructed.

## 10.6 Ranking, filters, semantic search and privacy

Initial ranking should distinguish retrieval quality from business boosting:
- Exact title or canonical entity-name match.
- Exact transcript phrase/word match.
- Typo-tolerant lexical match.
- Curated alias/phonetic match.
- Prefix match.
- Popularity, recency and followed entities as modest tie-breakers or explicit personalisation stages.

Do not hard-code a single global ranking formula before evaluating real queries. Maintain a labelled relevance corpus and tune Meilisearch searchable attributes, ranking rules, synonyms and application-level merging from measured results. Keep personalisation in Laravel so user-specific signals do not contaminate the shared public index.

Filters should include supported dimensions such as media type, language, segment type (spoken/sung), minister, event, organisation, location and publication date. Validate filter values in Laravel and ensure the corresponding attributes are configured as filterable in Meilisearch. Do not expose arbitrary filter expressions from the client.

Semantic search is a later enhancement. Evaluate Meilisearch's supported semantic/hybrid search and/or PostgreSQL pgvector with a self-hosted embedding model only after lexical search is measured. Semantic matches should be clearly lower-priority or separately labelled for exact lyric/quotation queries, because a meaning-related passage is not necessarily the words the user is looking for. Keep embeddings and vector indexes derived/rebuildable; do not make them a prerequisite for v1.

## 10.7 Search observability and evaluation

Record privacy-conscious search telemetry: query (subject to retention/redaction policy), selected scope/filters, latency, result count, clicked result, match type and zero-result outcome. Avoid collecting unnecessary personal data or exposing private queries to analytics providers.

Track:
- Search API p50/p95 latency and error rate.
- Meilisearch availability, task failures and indexing lag.
- Queue age/retry/dead-letter count for index jobs.
- Index document counts by type and eligible PostgreSQL counts.
- Zero-result rate and no-click rate.
- Search result click-through and timestamp-seek success.
- Precision/recall on a curated labelled test corpus, separated by language and query class.

Create a version-controlled search evaluation corpus covering exact phrase, typo, multiple typos, phonetic alias, prefix, missing/extra word, ASR correction, proper nouns, multilingual/code-switching, filters, unapproved media and stale transcript versions. Include regression tests for every accepted vocabulary/synonym change.

## 10.4 Feed and recommendations

Start with a transparent hybrid ranking system:
- Followed artists and organisations.
- Recently played and related media.
- New releases.
- Trending content.
- Similar genres/tags.
- Location-relevant events.
- Editorial collections.

Use user activity signals such as plays, completion, skips, likes, follows and playlist additions. Respect privacy settings and provide a way to clear history or influence recommendations.

Do not build a complex ML pipeline until the platform has enough meaningful interaction data.

---

# 11. Streaming delivery and playback continuity

## 11.0 Delivery architecture

Laravel is the control plane, not the media data plane. It authenticates the user, checks publication/entitlement, resolves the active package and issues short-lived playback access. The media bytes should be served by private object storage through a compatible signed delivery mechanism, Nginx/media gateway or CDN—not streamed through ordinary PHP workers.

Support HTTP range requests for progressive assets where used. For HLS, protect the master manifest, variant playlists, initialization segments, encryption keys (if used) and every media segment. A signed master URL alone is not sufficient if child resources can be fetched anonymously. Validate the chosen provider's signed URL/cookie behaviour with nested HLS requests on both mobile platforms before selecting the production delivery pattern.

Use private buckets and opaque object keys. Apply appropriate cache headers: immutable versioned segments can be cached for their lifetime, while signed manifests/access responses must not become publicly reusable beyond their authorisation policy. Public CDN caching is permitted only for intentionally public approved assets; private user-specific assets require access-aware caching and cache-key design.

## 11.0.1 Playback descriptor and asset resolution

`GET /api/v1/media/{media}/playback` should return a documented playback descriptor, not arbitrary client-supplied paths. Include media ID, duration, available modes, manifest/access URL, expiry, available rendition metadata, transcript availability/current version and relevant download entitlement. Resolve only a validated published package. Return a clear unavailable/processing response when no valid package exists. Refresh access before expiry without resetting playback position.

## 11.0.2 Adaptive and manual quality

- Auto delegates to the native adaptive track selector and should be the default.
- Manual quality maps to renditions that actually exist in the package; never advertise unavailable profiles.
- Distinguish audio bitrate from video resolution in the UI/API.
- Data Saver should prefer low-bitrate audio, avoid video autoplay/preloading and use conservative image/download settings; it must not promise a bitrate that the package does not contain.
- On manual switch, retain media ID, timeline position, play/pause state, speed and queue. Expect a possible short rebuffer and communicate it accurately.
- Record selected quality and observed rendition for diagnostics, not as a high-volume database write on every segment.

## 11.1 Media packaging

Package audio and video representations so they share:
- A common media identity.
- A common timeline.
- Aligned timestamps.
- Compatible segment boundaries.
- Consistent duration.
- A discoverable master manifest.

The media API returns a playback descriptor, not arbitrary storage paths:

```json
{
  "mediaId": "01...",
  "durationMs": 248000,
  "availableModes": ["audio", "video"],
  "manifestUrl": "short-lived-authorised-url",
  "audioRenditions": [],
  "videoRenditions": [],
  "transcriptAvailable": true
}
```

Actual response schema should be documented in OpenAPI and versioned.

## 11.2 Continuity requirements

Quality switch:
- Keep the same native player/session.
- Change track/rendition selection.
- Preserve position, queue and play state.
- Show a subtle quality-switching indicator only if buffering occurs.

Video to audio:
- Detach/hide video output while retaining native playback.
- Select audio-only rendition or audio-only presentation.
- Preserve timeline and queue.
- Avoid audible overlap or duplicate playback.

Audio to video:
- Attach video output to the existing session where supported.
- Select video rendition.
- Preserve timeline and audio.
- Handle decoder initialisation/rebuffer gracefully.

If native platform APIs cannot switch the packaged presentation in one session, implement a controlled fallback:
1. Capture media ID, position, play state and speed.
2. Prepare the new source before stopping the old source if possible.
3. Transition with a short audio crossfade only if it does not cause duplicate playback or phase issues.
4. Seek to the saved position.
5. Resume only if previously playing.
6. Verify no position drift.
7. Record transition metrics for testing.

Do not label fallback source replacement as gapless switching.

## 11.3 Authorisation and delivery

- Playback endpoints verify publication status and user entitlement.
- Return short-lived signed manifest/object URLs or use an authenticated media proxy.
- Ensure HLS child playlists and segments are also protected; signing only the master manifest is insufficient if child assets are private.
- Support HTTP range requests.
- Avoid proxying large media through PHP workers.
- Apply rate limits and abuse controls.
- Consider CDN caching only for public approved assets; private assets require correct cache-control and access policy.

---

# 12. Offline and download subsystem

Build a dedicated download manager, separate from just_audio's experimental cache.

Responsibilities:
- Queue and prioritise downloads.
- Select audio/video and quality.
- Download playlist items.
- Resume interrupted transfers.
- Persist progress.
- Verify file checksums.
- Detect insufficient storage.
- Support Wi-Fi-only mode.
- Handle cancellation and retry.
- Clean up orphaned files.
- Expose offline availability to UI.

Platform implementation:
- Android: Media3 download infrastructure for HLS where appropriate.
- iOS: AVFoundation offline HLS download APIs.
- Simple progressive audio files can use a background download package if its lifecycle guarantees meet requirements.

Store local download records in Drift:
- media ID
- selected mode
- quality/rendition
- local asset identifier/path
- download status
- bytes received/total
- checksum
- created/completed timestamps
- last error

Never assume a temporary streaming cache is a durable download. Explicit downloads must survive app restart and normal cache eviction.

---

# 13. Admin experience

The first release may use a responsive Laravel admin panel rather than implementing all administrative tools in Flutter. A web admin panel is preferable for detailed review, bulk catalogue maintenance and audit inspection.

The **user-facing web app is separate**: a Next.js application (`apps/web`) reusing the same Laravel `/api/v1` contract and server-side authorization. Admin/moderation tools may live in a responsive Laravel panel or in the Next.js app; authorization is always server-side.

Admin features:
- Review queue with filters.
- Submission preview.
- Transcript correction.
- Entity matching and duplicate resolution.
- Approve/reject/request revision.
- Published metadata editing with version history.
- Artist/event/organisation/venue/location management.
- User lookup and moderation.
- Role assignment (Super Admin only).
- Audit log.
- Processing job status and retry controls.
- Storage/queue/search health dashboards.

If a Flutter admin interface is later required, reuse API permissions and domain actions. Never duplicate authorization logic only in the mobile client.

---

# 14. Infrastructure and deployment

## 14.1 Local development

Use Docker Compose for:
- PostgreSQL + PostGIS.
- Redis.
- Meilisearch.
- S3-compatible object storage.
- Laravel API.
- Laravel queue worker/Horizon.
- FFmpeg worker.
- Transcription worker.
- Nginx.
- Prometheus/Grafana optionally.

Flutter runs on the host machine or emulator. Provide a development storage adapter and seed data.

## 14.2 Environments

Maintain:
- Local development.
- Automated test.
- Staging.
- Production.

Use separate buckets, databases, keys and search indexes per environment. Never copy production media or personal data into development without sanitisation and permission.

## 14.3 Production topology

Start with managed or dedicated Linux infrastructure sized to workload:
- API/web node.
- Queue/media worker node(s).
- Database node with backups.
- Object storage and delivery node/service.
- Search service.

FFmpeg and Whisper workloads must not starve Laravel API processes. Use separate queues and worker resource limits. Transcription may benefit from GPU, but benchmark CPU quantised models first.

## 14.4 Backups and disaster recovery

- Automated PostgreSQL backups and point-in-time recovery where possible.
- Object storage replication/versioning or backup.
- Meilisearch rebuild procedure from database.
- Redis treated as recoverable queue/cache; ensure failed jobs are visible.
- Document restore drills.
- Define retention and recovery objectives.
- Test restoring a database and a sample media asset.

---

# 15. Security, privacy and abuse prevention

Implement:
- HTTPS everywhere.
- Secure mobile token storage.
- Token revocation and device/session management.
- Rate limiting.
- Request validation and file-signature validation.
- Private object storage.
- Signed URLs with short expiry.
- Strict authorization policies.
- Audit logs for privileged operations.
- Protection against IDOR and mass assignment.
- No client control of approval, role or publication fields.
- File size, duration and codec limits.
- Malware scanning where practical.
- Content reporting and takedown workflow.
- Secrets management.
- Dependency and container image scanning.
- Least-privilege storage credentials.
- Database least privilege and encrypted backups.
- Privacy-conscious analytics and retention.

For copyrighted content, require uploaders to declare that they have the rights or permission to upload/distribute the material. Define a takedown process and legal review before public launch. Approval by an admin does not itself establish copyright permission.

---

# 16. Testing strategy

## 16.1 Flutter unit tests

Test:
- Playback controller state transitions.
- Queue management.
- Mode and quality changes.
- Position preservation.
- Transcript active-segment lookup.
- Search filters and result mapping.
- Upload state machine.
- Download state machine.
- Offline availability.
- Repository error mapping.

Use fake playback engines to test controller logic independently of native plugins.

## 16.2 Flutter integration/device tests

Run on physical iOS and Android devices. Playback correctness cannot be established by widget tests alone.

Required playback matrix:
- Audio HLS playback.
- Video HLS playback.
- Automatic bitrate adaptation.
- Manual quality change.
- Video to audio at several timestamps.
- Audio to video at several timestamps.
- Pause then switch mode.
- Switch while buffering.
- Switch on weak network.
- Background audio.
- Lock-screen controls.
- Headphone unplug.
- Phone call/audio focus interruption.
- Bluetooth route change.
- App background/foreground.
- App termination/restart.
- Offline downloaded audio.
- Offline downloaded HLS video if supported.

Measure:
- Position difference before/after transition.
- Transition time.
- Audible gap/overlap.
- Rebuffer duration.
- Memory use.
- Battery impact.

## 16.3 Laravel tests

- Unit tests for domain actions.
- Feature tests for endpoints.
- Policy tests for every role.
- Tests that pending submissions are never public.
- Tests that users cannot approve own uploads.
- Tests that only Super Admin can assign/revoke admin.
- Tests that final Super Admin cannot be removed.
- Workflow transition tests.
- Idempotency tests.
- Queue retry/failure tests.
- Search indexing and de-indexing tests.
- Signed URL expiry/access tests.

## 16.4 Media pipeline tests

Maintain a small test corpus:
- Audio MP3/AAC/FLAC/WAV.
- Video MP4 with common codecs.
- Portrait and landscape video.
- Rotated video.
- Variable frame rate.
- No audio track.
- Corrupt/truncated files.
- Long recording.
- Low-bitrate recording.
- Speech and music examples with verified transcript references.

Validate output manifests and segment alignment. Test actual output on iOS and Android.

## 16.5 Security tests

- IDOR attempts.
- Upload path manipulation.
- MIME spoofing.
- Oversized upload.
- Expired signed URL.
- Private segment access.
- Role escalation.
- Mass assignment of `approved` or `role`.
- Search leakage of pending media.
- Search leakage after unpublish/takedown while deletion jobs are delayed or retried.
- Search result referencing stale transcript revision.
- Search key/master-key exposure and arbitrary client-supplied filter injection.
- Admin self-approval.
- Concurrent Super Admin demotion attempts.

---

# 17. Performance and operational requirements

Set measurable targets after establishing baseline hardware and representative files.

Initial engineering goals:
- API metadata endpoints should remain responsive under normal load.
- Large file transfers bypass PHP application memory.
- Media processing never blocks a user request.
- Search indexes only public content; Laravel re-authorises every returned candidate against PostgreSQL.
- Transcript lookup returns timestamped segments efficiently and preserves relevance order after canonical-record hydration.
- Search indexing lag, failed tasks, zero-result rate and relevance quality are observable.
- Feed endpoints use pagination and avoid N+1 queries.
- Playback manifest/segment delivery supports range and CDN caching where safe.
- Workers have bounded concurrency and memory limits.
- Queue age, processing duration and failure rates are monitored.

Monitor:
- API latency and error rate.
- Upload success/failure.
- Processing queue age.
- FFmpeg failure rate and processing time.
- Transcription duration and failure rate.
- Search indexing lag.
- Playback startup time.
- Rebuffer rate.
- Mode/quality transition time.
- Download failure/resume rate.
- Storage growth and egress.

Do not collect more user listening data than needed. Define retention and consent policies.

---

# 18. Phased implementation plan

Implement in vertical slices. The mobile playback proof of concept should be started early, even before the full catalogue is complete.

## Phase 0 — Architecture decisions and repository bootstrap

Tasks:
- Create monorepo.
- Add `AGENTS.md`, this `plan.md` and README.
- Create Laravel and Flutter applications.
- Configure Docker Compose for PostgreSQL, Redis, Meilisearch and object storage.
- Establish code formatting, linting and CI.
- Add architecture decision records (ADRs).
- Create the `design/` documentation structure for Figma references, tokens, component mapping, interaction states and visual validation.
- If the Figma file is available, record its page/frame references and establish the initial token/component mapping; otherwise create the templates without inventing design values.
- Pin dependencies and document supported versions.
- Create environment templates without secrets.

Acceptance:
- A developer can clone the repository and start local infrastructure.
- Laravel health endpoint works.
- Flutter app launches on Android and iOS.
- Design documentation structure exists and clearly identifies whether Figma access is configured.
- CI runs basic tests and static checks.

## Phase 1 — Playback feasibility spike (high priority)

Tasks:
- Create a minimal Flutter playback test app.
- Implement just_audio audio HLS playback.
- Implement native video HLS playback.
- Prototype shared Media3 player with detachable video surface.
- Prototype AVPlayer with detachable AVPlayerLayer.
- Test audio/video presentation switching without replacing native session.
- Test adaptive and manual quality selection.
- Test background audio and interruptions.
- Compare unified native bridge with separate just_audio/video_player players.
- Write an ADR selecting the production approach.

Acceptance:
- Demonstrate mode changes at the same timestamp on both platforms.
- Demonstrate quality changes without resetting queue or position.
- Document any unavoidable rebuffer and platform-specific limitations.
- Select and document the implementation; do not proceed on assumptions.

## Phase 2 — Identity, database and permissions

Tasks:
- Create core schema and migrations.
- Implement Sanctum authentication.
- Implement roles and granular permissions.
- Implement user profile endpoints.
- Implement audit logging.
- Add Super Admin safeguards.
- Add authorization policies and tests.

Acceptance:
- Users can register/login/logout.
- All users can upload permission-wise.
- Only Super Admin can assign/revoke admin.
- Admin cannot approve own submission.
- Final Super Admin cannot be removed.
- Authorization tests pass.

## Phase 3 — Catalogue foundation

Tasks:
- Implement artists, organisations, events, venues, locations, albums and genres.
- Implement aliases and search normalisation.
- Implement entity pivot relationships.
- Implement catalogue CRUD permissions.
- Implement duplicate candidate matching.
- Add admin catalogue screens.

Acceptance:
- One artist/event/organisation can be associated with many media records.
- Existing entities can be searched and linked.
- Duplicate suggestions do not automatically merge records.

## Phase 4 — Upload orchestration and private storage

Tasks:
- Implement upload session creation.
- Implement direct multipart/presigned uploads.
- Implement completion verification and checksums.
- Persist upload state.
- Add quota and validation rules.
- Add Flutter upload flow with progress/resume/retry.
- Add private uploader/admin preview access.

Acceptance:
- Large files do not pass through PHP memory.
- Interrupted uploads can resume where storage provider supports it.
- Server and client reconcile multipart state after app restart.
- Completion is idempotent and checksum/size verification is tested.
- Expired multipart sessions are safely aborted by cleanup.
- Pending uploads are private.
- Invalid or spoofed files are rejected server-side.

## Phase 5 — Media processing and transcription

Tasks:
- Implement per-stage processing records, idempotency keys, correlation IDs and separate queues/resource limits.
- Implement ffprobe inspection and server-side validation in an isolated worker.
- Implement explicit audio-stream selection and normalized transcription audio extraction.
- Implement FFmpeg thumbnails, optional waveform, audio renditions, video renditions and HLS packaging.
- Align audio/video timestamps and validate manifests, segment continuity and codec compatibility.
- Implement faster-whisper worker behind a replaceable transcription interface; benchmark whisper.cpp as an alternative.
- Chunk long recordings safely and translate chunk-relative timestamps to the canonical media timeline.
- Store raw transcript versions, segment timing, language and model provenance; support optional word timings.
- Implement transcript correction/versioning and a later forced-alignment hook.
- Implement independently retryable stages, cleanup and failed-job administration.
- Add representative speech/music test corpus including Nigerian English, Pidgin and relevant languages.

Acceptance:
- Supported sample audio/video files pass probe and validation and produce verified playable HLS packages.
- Video uploads produce audio-only renditions and video renditions sharing a validated timeline.
- Rendition generation does not upscale source media or create unsupported quality options.
- Transcripts contain ordered timestamped segments on the original media timeline.
- Machine transcript is distinguishable from corrected/verified lyrics and remains auditable.
- A failed transcription does not require repeating successful encoding; a failed rendition does not discard successful outputs.
- Long recordings process within documented resource limits and chunk offsets are correct.
- Processing progress, retries and actionable failure states are visible to uploader/admin.
- Worker resource limits and temporary-file cleanup are tested.

## Phase 6 — Editable drafts and editorial workflow

Tasks:
- Implement separate processing and editorial statuses.
- Generate metadata draft.
- Implement extraction provenance and confidence.
- Build Flutter draft editor.
- Build entity search/select/create-proposal UI.
- Implement submit-for-review.
- Build admin review queue and media preview.
- Implement approve/reject/request-revision.
- Add immutable review history and versioning.
- Add publication outbox/indexing jobs.

Acceptance:
- Every registered user can upload.
- Uploaded media remains invisible publicly until approved.
- Uploader can edit extracted details and link existing entities.
- Admin can request revision with reason.
- Approval publishes content and indexes it.
- Rejection does not expose media.
- Admin cannot approve own submission.

## Phase 7 — Unified playback production implementation

Tasks:
- Implement global playback controller.
- Implement selected native engine behind interface.
- Integrate just_audio where appropriate.
- Integrate Media3 and AVPlayer native bridge.
- Implement audio/video mode selection using the Phase 1 native architecture decision.
- Implement playback descriptor and short-lived manifest/segment authorisation.
- Validate protected nested HLS manifest/segment access and refresh behaviour.
- Implement adaptive quality.
- Implement manual quality controls mapped only to available renditions.
- Implement Data Saver policy across playback and preloading.
- Implement queue, repeat, shuffle and playback speed.
- Implement background playback and system controls.
- Implement audio focus/interruption handling.
- Implement lyrics/transcript synchronisation.
- Implement timestamp deep links.

Acceptance:
- Playback persists across navigation.
- Quality change preserves playback state.
- Audio/video switching preserves playback timeline.
- No duplicate audio sessions.
- Background audio and lock-screen controls work on both platforms.
- Device playback test matrix passes.

## Phase 8 — Search and discovery

Tasks:
- Deploy and pin a tested Meilisearch Community Edition version; document the self-hosted MIT Community Edition versus optional Cloud/Enterprise boundaries and the operational cost of self-hosting.
- Integrate Laravel Scout and the Meilisearch PHP SDK only as appropriate for the installed Laravel version. Keep public indexing behind an application SearchIndexer/outbox boundary; do not let arbitrary Eloquent saves publish drafts.
- Define and version index settings: searchable/displayed/filterable/sortable attributes, ranking configuration, synonyms, typo tolerance and index names.
- Implement durable outbox events, idempotent queued index jobs, retry/reconciliation and a safe rebuild/swap runbook.
- Implement public-only media/entity indexing and one document per timestamped transcript segment.
- Implement transcript version handling, stale-document removal, unpublish/takedown deletion and database re-authorisation on every public result.
- Implement query normalisation, built-in typo tolerance, curated synonyms, approved vocabulary aliases and a measured English phonetic-alias experiment. Keep arbitrary n-gram matching and semantic retrieval out of v1 unless evidence justifies them.
- Implement Laravel search services, result merging/ranking, batch hydration, validated filters, pagination and a stable API response with match type and transcript timestamps.
- Implement Flutter search UI, category/language filters, transcript snippets, correction/empty states and timestamp jump.
- Add a labelled search corpus for exact, typo, phonetic, prefix, missing-word, ASR-confusion, proper-noun and Nigerian/multilingual cases.
- Add search metrics, indexing-lag monitoring, queue failure alerts and a documented index rebuild/restore exercise.
- Implement trending/recently added feeds separately from lexical relevance ranking.

Acceptance:
- Exact title, artist, entity and transcript phrase matches work and rank above approximate matches.
- Demonstrated typo and prefix cases return relevant results without unacceptable false positives.
- Curated aliases improve recall without altering canonical transcript text.
- Search result opens the canonical media at the correct millisecond timestamp.
- Pending, rejected, private, unpublished and stale transcript-version content never leaks through public search, including during indexing delays and deletion failures.
- Search API re-checks current database publication/visibility state and preserves relevance order after hydration.
- Index jobs are retryable/idempotent; indexing lag and failures are observable.
- Search indexes can be rebuilt from PostgreSQL and a rebuild can be swapped without an avoidable public-search outage.
- Precision/recall and zero-result baselines are recorded for the labelled test corpus.

## Phase 9 — Playlists, library and personalisation

Tasks:
- Implement playlists and ordered items.
- Implement likes and follows.
- Implement playback history.
- Implement feed ranking v1.
- Implement recently played and continue listening.
- Implement recommendations based on follows, genres, activity and trends.
- Add privacy controls for history where required.

Acceptance:
- Users can create/edit/reorder playlists.
- Queue and playlist state survive app navigation.
- Feed is paginated and explainable.
- Recommendations never include unpublished content.

## Phase 10 — Offline downloads and data saver

Tasks:
- Implement download manager abstraction.
- Implement Android Media3 downloads.
- Implement iOS offline HLS downloads.
- Implement SQLite download records.
- Implement playlist download selection.
- Implement quality selection and Wi-Fi-only setting.
- Implement storage usage and cleanup.
- Implement offline playback and partial-playlist states.
- Implement temporary cache eviction separately from explicit downloads.

Acceptance:
- Downloaded content plays with network disabled.
- Explicit downloads survive app restart.
- Cache eviction never removes explicit downloads.
- Interrupted downloads recover according to platform capability.
- Offline state is clear in the UI.

## Phase 11 — Administration, moderation and hardening

Tasks:
- Complete admin review experience.
- Add user moderation and reporting.
- Add copyright/rights declaration and takedown workflow.
- Add audit log UI.
- Add processing health and retry controls.
- Add security tests.
- Add rate limits and abuse protection.
- Complete backup/restore runbooks.

Acceptance:
- All privileged operations are audited.
- Takedown can remove media from public API, search and playback.
- Private assets remain inaccessible without authorisation.
- Backup restore has been tested.

## Phase 12 — Release readiness

Tasks:
- Run full device matrix.
- Run load tests on API, search and media delivery.
- Measure transcoding/transcription costs per media hour on target hardware.
- Verify storage/egress estimates.
- Configure production monitoring and alerts.
- Complete privacy policy, terms and copyright processes.
- Prepare app store assets and release builds.
- Perform staged rollout and crash monitoring.

Acceptance:
- No known critical security defects.
- Playback continuity requirements pass on supported devices.
- Restore and incident runbooks exist.
- Production monitoring is operational.
- App store builds pass platform review requirements.

---

# 19. Suggested OpenCode task prompts

Use these prompts one at a time. OpenCode should read `plan.md` and `AGENTS.md` before beginning each task.

## Prompt A — Repository bootstrap

"Read plan.md and AGENTS.md. Implement Phase 0 only. Create the monorepo structure, Laravel API, Flutter app, Docker Compose infrastructure, environment examples, CI, formatting and health checks. Do not implement product features yet. Run all available checks and report the result."

## Prompt B — Playback feasibility

"Read the playback requirements in plan.md. Build a minimal Flutter proof of concept to compare just_audio plus video_player against a shared native Media3/AVPlayer session. Test HLS audio, HLS video, quality changes and audio/video mode changes at the same position. Do not build the full app. Record platform-specific findings and recommend an architecture in an ADR."

## Prompt C — Database and authorization

"Implement Phase 2 and the initial catalogue schema from plan.md. Use Laravel migrations, models, policies, factories and feature tests. Enforce Super Admin-only admin assignment, no self-approval and protection of the final Super Admin. Do not rely on Flutter for authorization."

## Prompt D — Upload and processing pipeline

"Implement upload orchestration and media processing according to Phases 4 and 5. Use private S3-compatible storage, direct multipart upload, checksums, FFmpeg/ffprobe and an isolated transcription worker. Jobs must be idempotent and independently retryable. Add integration tests using sample media."

## Prompt D2 — Media pipeline vertical-slice proof

"Read the media ingestion, transcription, storage and streaming sections of plan.md. Implement a narrow end-to-end vertical slice using one audio file and one video file: direct multipart upload to private S3-compatible storage; server-side object verification; ffprobe inspection; isolated FFmpeg extraction and HLS packaging; timestamped faster-whisper transcript; PostgreSQL transcript/asset records; protected playback descriptor and HLS child-resource delivery; Flutter/native playback on Android and iOS. Keep transcription and encoding independently retryable. Include a runbook, sample fixtures, automated tests and measured results. Do not implement the whole catalogue or assume audio/video switching works until demonstrated on physical devices. Record unresolved provider/player limitations in an ADR." 

## Prompt E — Editorial workflow

"Implement the complete submission state machine and editable metadata draft from Phase 6. Keep processing and editorial states separate. Add entity candidate matching, existing entity selection, revision requests, immutable review history and approval tests. Ensure no unapproved media is public or searchable."

## Prompt F — Mobile application foundation

"Read plan.md, AGENTS.md and the design/ documentation before coding. If Figma MCP is configured, inspect the referenced Figma frames/components; otherwise use the supplied Dev Mode references and exported assets. Implement the five-destination navigation (Home, Search, Library, Ministers, Profile), preserving each tab's navigation state. Upload management belongs under Profile > My Uploads, not in the bottom bar. Build the global mini-player above the bottom bar and a separate immersive Now Playing route. Treat the approved Figma file as the visual source of truth: map tokens and reusable components into Flutter rather than copying generated code wholesale. Make Now Playing lyrics-first, including synchronized, unsynchronized, manual-scroll and unavailable-lyrics states. Implement screen-by-screen, run on emulator/device, capture screenshots and compare with the relevant Figma frames. Use Riverpod, go_router, Dio and Drift, repository abstractions and mock data only where backend endpoints are not yet available. Do not invent missing design details; report ambiguities."

## Prompt F2 — Figma design-system integration and visual validation

"Read plan.md and all files under design/. Inspect the approved Figma foundations, components and screen frames using the configured Figma MCP integration when available; otherwise use Dev Mode references and exported assets. Do not invent Figma properties. Create/update the Flutter theme tokens and the Figma-to-Flutter component mapping. Implement only the design-system foundation and one representative screen/component set first. Validate the result with emulator screenshots at matching viewports. Report token mismatches, missing variants, responsive differences and unresolved design questions. Do not implement all product screens in this task."

## Prompt G — Unified player

"Implement the production playback architecture selected by the playback ADR. Keep the public Dart API behind UnifiedMediaPlayer. Preserve media ID, position, queue, speed and play state across quality and mode changes. Implement background controls and interruption handling. Add unit, integration and physical-device tests. Do not claim gapless transitions unless measured."

## Prompt H — Search, typo tolerance and timestamp navigation

"Read sections 10.1–10.7 of plan.md before implementation. Implement Meilisearch Community Edition integration for this Laravel version using Laravel Scout/Meilisearch PHP SDK where appropriate, but keep indexing behind the application's SearchIndexer and durable outbox so Eloquent saves cannot accidentally publish drafts. Configure and version index settings. Implement public media/entity indexes and one timestamped document per approved transcript segment. Add queued idempotent upsert/delete jobs, retries, reconciliation, index rebuild/swap and indexing-lag observability. Implement conservative query normalisation, Meilisearch typo tolerance, curated synonyms, approved vocabulary aliases and a measured phonetic alias approach; do not claim arbitrary substring matching or add n-grams/semantic search to v1 without evidence. Preserve canonical transcript text and version history. Implement Laravel search services that validate input, search relevant indexes, merge/deduplicate/rank results, batch-hydrate PostgreSQL records, re-check publication/visibility, preserve relevance order and return timestamp/match-type fields. Implement Flutter filters, excerpts, correction/empty states and exact timestamp navigation. Add a labelled relevance corpus covering exact phrases, one/multiple typos, phonetic variants, prefixes, missing words, ASR confusions, proper nouns, Nigerian English/Pidgin and selected multilingual cases. Test unpublish/takedown, stale revisions, delayed deletion, private content, arbitrary filter injection, index rebuild and master-key secrecy. Report precision/recall, false positives, latency and indexing lag. Do not expose Meilisearch master credentials to Flutter."

## Prompt I — Offline downloads

"Implement the platform-specific download managers described in plan.md. Support selected quality, playlist downloads, resumability, Wi-Fi-only, storage reporting and offline playback. Keep explicit downloads separate from temporary cache. Test app restart and offline operation on iOS and Android."

## Prompt J — Production hardening

"Review the repository against every security, privacy, performance, monitoring, backup and release-readiness requirement in plan.md. Produce a gap report first. Then fix issues in small batches, adding regression tests. Do not make broad architectural changes without an ADR."

---

# 20. Architecture decisions to record before full implementation

Create ADRs for the following:

1. Monorepo versus separate repositories.
2. S3-compatible storage provider and licence review.
3. HLS packaging format, codecs and segment duration.
4. Unified native player versus separate audio/video players.
5. Whether just_audio is used in production, and for which playback modes.
6. Manual HLS rendition-selection implementation on Android and iOS.
7. Offline HLS download implementation.
8. Transcription model and hardware requirements.
9. Transcript correction/versioning model.
10. Meilisearch Community Edition/Cloud choice, index structure, Scout versus explicit SDK/outbox integration, typo/alias strategy and rebuild process.
11. Public versus private media delivery and signed URL strategy.
12. Copyright, moderation and takedown policy.

Each ADR should state context, options, decision, consequences, test evidence and revisit conditions.

---

# 21. Critical risks and mitigations

| Risk | Mitigation |
|---|---|
| Audio/video switch causes audible gap | Early native playback spike; aligned HLS timelines; physical-device testing |
| just_audio lacks required manual rendition controls | Isolate native extension behind playback interface |
| iOS and Android behave differently | Platform-specific integration tests and explicit capability reporting |
| Music transcription is inaccurate | User correction, confidence/provenance, benchmark real recordings |
| Duplicate artist/event records | Entity matching and admin duplicate resolution |
| Pending uploads leak | Private storage, strict API policies, public-only search indexing |
| Large uploads fail on mobile networks | Multipart/resumable uploads and local task persistence |
| Offline HLS is unreliable | Native download APIs and app lifecycle tests |
| Worker overload | Separate queues, concurrency limits and resource monitoring |
| Search index becomes stale | Transactional outbox, idempotent retry, reconciliation and rebuild/swap procedure |
| Typo tolerance returns irrelevant transcript hits | Conservative typo settings, curated aliases, labelled precision/recall corpus and false-positive review |
| Private or unpublished transcript leaks through stale index | Public-only indexing plus PostgreSQL re-authorisation and asynchronous deletion tests |
| Meilisearch feature assumed to be free but is Enterprise-only | Pin Community Edition scope; verify edition matrix before adopting advanced features |
| Storage/egress costs grow | Quality profiles, lifecycle policy, usage monitoring and capacity planning |
| Copyright disputes | Rights declaration, moderation, takedown and retention procedures |

---

# 22. First implementation milestone

Do not begin by building every screen.

The first milestone should prove the two hardest architectural risks:

**A. Playback proof**
- Flutter app on Android and iOS.
- HLS audio and video.
- One shared native playback session if feasible.
- Audio/video mode switch at the same timestamp.
- Quality change without resetting playback.
- Background audio.

**B. Upload-to-draft proof**
- User authenticates.
- User uploads one sample video.
- Server stores it privately.
- FFmpeg extracts audio and creates test renditions.
- Transcription worker creates timestamped transcript.
- Laravel creates a draft with extracted fields.
- User edits the draft and links an existing artist/event.
- Submission appears in admin review.
- Public API cannot access it before approval.

Once both vertical slices work, continue with catalogue, discovery, playlists, offline downloads and recommendation features.

**Final implementation principle:** Prioritise correctness of media identity, editorial privacy and playback continuity over early feature breadth. These three decisions determine whether the platform can grow without expensive architectural rewrites.
