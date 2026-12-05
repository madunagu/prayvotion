# Unified timeline content schema — media, events, posts, devotionals

> This is the implementation schema for the expanded feed requested on 2026-12-05.
> It extends `plan.md` §5.2.1 (Home) and §7.2/§7.4 (catalogue/editorial). Media
> remains the canonical logical entity with one playback timeline; written posts and
> devotionals are separate content entities surfaced in the same timeline.

## 1. Content types in the timeline

| Type | Source table | Public rules | Presentation |
|---|---|---|---|
| `media` | `media` | `publication_status = published` | Artwork + title + reasons → media detail/player |
| `event` | `events` | `starts_at >= now` (future/upcoming) | Date + title + venue/location → event detail |
| `post` | `written_posts` + `post_images` | `publication_status = published` | First carousel image + title + excerpt → post detail with full carousel |
| `devotional` | `devotionals` | `publication_status = published` | Theme + image + prayer-point count → devotional detail |

Feed items are **derived projections**: authoritative content stays in PostgreSQL;
the API re-checks visibility on every request. No unapproved content enters the feed.

## 2. Written posts

`written_posts`:
- `id` ULID PK
- `author_id` ULID → users
- `title` string
- `body` text (markdown/plain text; sanitised on output)
- `excerpt` string? (optional editorial summary; else derived from body)
- `publication_status` string (reuse `PublicationStatus`)
- `published_at` timestamp?, `created_at`, `updated_at`

`post_images` (ordered carousel; a post may have 0..N images):
- `id` ULID PK, `post_id` ULID → written_posts
- `sequence` uint — display order in the carousel
- `image_object_key` string? (private S3 object; signed URL at output)
- `image_url` string? (public editorial/demo URL; used when present)
- `caption` string?, `alt_text` string? (accessibility)
- unique `(post_id, sequence)`

Rules: client cannot set publication status; only authorised editors can create/
publish; image bytes are never proxied through PHP in production; private keys are
never returned raw. The first image in `sequence` order is the timeline thumbnail;
the full ordered list is returned on post detail for the carousel.

## 3. Devotionals

`devotionals`:
- `id` ULID PK, `author_id`, `title` (theme), `summary` text?, `body` text?
- `image_object_key` string?, `image_url` string?
- `publication_status`, `published_at`, timestamps

`devotional_prayer_points`:
- `id` ULID PK, `devotional_id`, `sequence` uint, `title` string?, `body` text
- unique `(devotional_id, sequence)` — ordered list around the theme

`scripture_references`:
- `id` ULID PK, `book` string, `chapter` uint, `verse_start` uint,
  `verse_end` uint?, `translation` string? (default `KJV`), `text` text?,
  `url` string? (optional public source link)

`devotional_scripture_references` pivot:
- `devotional_id`, `scripture_reference_id`, `prayer_point_id` ULID?,
  `relation` string (`theme` | `prayer_point`), `context` text?
- PK `(devotional_id, scripture_reference_id, prayer_point_id, relation)` simplified
  to `(devotional_id, scripture_reference_id, relation)` for v1; a scripture can be
  linked to the devotional theme or one prayer point.

A devotional therefore has: a theme, an ordered list of prayer points, and scripture
references attached either to the whole theme or to specific prayer points.

## 4. Editorial state & privacy

All three new content types use `PublicationStatus`:
`draft`, `pending_review`, `rejected`, `published`, `unpublished`.
Only `published` is public. Admin/moderation actions are audited with
`AdminAuditLog`. Takedown sets `unpublished` and writes a search outbox event.

## 5. Timeline projection (API)

`GET /api/v1/home` and `GET /api/v1/timeline` return:
```json
{
  "data": [
    {
      "type": "post|devotional|media|event",
      "id": "ULID",
      "title": "...",
      "excerpt": "...",
      "image_url": "https://...",
      "published_at": "ISO-8601 UTC",
      "score": 1.0,
      "reasons": ["new_release"],
      "data": { "...type-specific fields..." }
    }
  ]
}
```
Backward compatibility: media items also include `media_id` and `reasons`.

Detail endpoints:
- `GET /api/v1/posts/{id}` (includes ordered `images` carousel with signed/public URLs)
- `GET /api/v1/devotionals/{id}` (includes ordered prayer points + scripture refs)
- `GET /api/v1/events/{id}` (existing catalogue entity)

## 6. Client models

**Mobile (Dart):** `TimelineItem` with `type`, `id`, `title`, `excerpt`,
`imageUrl` (first carousel image), `publishedAt`, `score`, `reasons`, `payload`.
`PostDetail` with `images: List<PostImage>` rendered in a horizontal `PageView`
carousel with dots/index and captions/alt text. `Devotional` with
`prayerPoints: List<DevotionalPrayerPoint>` where each point has `scriptures`.
**Web (TS):** mirror interfaces in `lib/types.ts`; post detail uses a swipeable
image carousel with dots and keyboard-accessible controls.

## 7. Verification

- Feed contains all four types when seeded.
- Pending/draft/rejected content never appears.
- Devotional detail preserves prayer-point order and scripture linkage.
- Mobile + web render each type with distinct cards and navigate to detail.
