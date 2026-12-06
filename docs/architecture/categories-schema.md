# Categories schema — many-to-many for media/audio and events

## Goal
A media item (audio or video) and an event may each belong to **multiple categories**.
Categories are canonical, reusable records (e.g. Worship, Prophetic, Prayer, Teaching,
Conference). This complements existing `media_genres` and entity pivots; categories
are first-class, user-visible taxonomy rather than private editorial tags.

## Tables

### `categories`
| Column | Type | Notes |
|---|---|---|
| id | ULID PK | Stable |
| name | string unique | Display name |
| slug | string unique | URL/filter key, kebab-case |
| description | text? | Optional |
| color | string? | **Token name** only (e.g. `primary`), never raw hex in clients |
| created_at / updated_at | timestamps | UTC |

### `categorizables` (polymorphic pivot)
| Column | Type | Notes |
|---|---|---|
| id | ULID PK | |
| category_id | ULID → categories | |
| categorizable_type | string | allow-listed: `media`, `event` |
| categorizable_id | ULID | target id |
| created_at | timestamp | |
| unique | `(category_id, categorizable_type, categorizable_id)` | prevents duplicates |

Index: `(categorizable_type, categorizable_id)` for fast hydration.

## API
| Method | Path | Access | Description |
|---|---|---|---|
| GET | `/api/v1/categories` | public | All categories |
| GET | `/api/v1/categories?type=media&id=` | public | Categories for a target |
| POST | `/api/v1/categories/{category}/attach` | admin/editor | `{type, id}` |
| DELETE | `/api/v1/categories/{category}/detach?type=&id=` | admin/editor | Remove link |

Public reads only return categories attached to **public** targets. Attachment to
unpublished media is allowed for drafts but never exposed publicly until publication.
Client cannot supply arbitrary morph types — `CategorizableType` enum allow-list.

## Seed examples
Categories: Worship, Prophetic, Prayer, Teaching, Deep Chants, Conference, Worship Night.
Sample assignments: `My Desire` → Worship, Prophetic; `one-sound` → Deep Chants,
Worship; events → Worship Night, Conference.

## Clients
- Media detail / event detail show category chips.
- Web detail pages show the same chips; filters can use `slug` later.
- Search indexing may include category slugs as filterable attributes (later slice).

## Verification
- One media/event can have many categories; one category can be used by many targets.
- Duplicate attach is idempotent.
- Only allow-listed target types; no private categories leaked for unpublished media.
