# Comments schema — media, posts, devotionals, events

## Goal
One comment system for every public content type: `media` (audio and video), `post`,
`devotional`, and `event`. Comments are **server-side moderated**, never trusted from
the client, and only visible on public content.

## Table: `comments`
| Column | Type | Notes |
|---|---|---|
| id | ULID PK | Stable client key |
| user_id | ULID | Author, FK to users |
| commentable_type | string | `media`, `post`, `devotional`, `event` |
| commentable_id | ULID | Target entity id (morph without Laravel class names) |
| parent_id | ULID? | Optional threaded reply; null = top-level |
| body | text | 1–2000 chars, trimmed |
| status | string | `visible`, `hidden`, `flagged`, `deleted` |
| hidden_reason | text? | Moderator reason (not shown publicly) |
| moderated_by | ULID? | Reviewer |
| moderated_at | timestamp? | UTC |
| created_at / updated_at | timestamps | UTC |

Indexes: `(commentable_type, commentable_id, status, created_at)`,
`(user_id, created_at)`, `(parent_id)`. Polymorphic string type is allow-listed in
`CommentableType` enum to avoid arbitrary morph injection.

## Visibility rules
- Public read: only `status = visible` and only when the target is **publicly
  accessible** (`media.published`, `post.published`, `devotional.published`, any
  event). The API re-checks target visibility in PostgreSQL on every request.
- Pending/unpublished media and revisions never expose comments.
- Hidden/flagged comments return 404 to non-moderators.
- Author may edit/delete their own visible comment within a documented window;
  admins may hide/restore any comment (audited).

## Endpoints
| Method | Path | Access | Description |
|---|---|---|---|
| GET | `/api/v1/comments?type=&id=&page=` | public | Visible top-level comments (paginated) |
| GET | `/api/v1/comments/{comment}/replies` | public | Visible replies |
| POST | `/api/v1/comments` | auth | `{type, id, body, parent_id?}` (rate limited) |
| PATCH | `/api/v1/comments/{comment}` | author/admin | Edit `{body}` |
| DELETE | `/api/v1/comments/{comment}` | author/admin | Soft delete |
| POST | `/api/v1/admin/comments/{comment}/hide` | admin | `{reason}` |
| POST | `/api/v1/admin/comments/{comment}/restore` | admin | Restore visibility |

## Threading
`parent_id` allows one level of replies in v1. A reply inherits the target's
visibility. Replies to hidden/deleted parents are hidden too.

## Abuse prevention
Rate limit creation; profanity/spam hooks are extension points; no client-supplied
status, moderation fields, user id or target visibility. Audit all moderation actions.

## Clients
- Flutter: `Comment` entity, repository, `CommentsSheet`/`CommentsList` reusable
  widget used from media detail, post detail, devotional detail and event detail.
- Web: `Comment` type + `<Comments>` component embedded on the same detail pages.

## Verification
- Comments only on public targets; pending media returns 404.
- Only author/admin can edit/delete; admin hide/restore audited.
- Thread order stable; pagination works; no PII in logs.
