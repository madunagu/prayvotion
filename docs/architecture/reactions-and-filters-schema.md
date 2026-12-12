# Reactions, category filters and event detail — schema (2026-12-11)

> Companion to `plan.md` §5.2/§5.6/§7.2 and `docs/architecture/categories-schema.md`,
> `docs/architecture/comments-schema.md`. Implements the next bounded slice.

## 1. Comment reactions

### Table `comment_reactions`
| Column | Type | Notes |
|---|---|---|
| id | ULID PK | |
| comment_id | ULID → comments | |
| user_id | ULID → users | |
| reaction | string enum | `like`, `love`, `pray`, `amen`, `fire` |
| created_at / updated_at | timestamps | UTC |
| unique | `(comment_id, user_id)` | one active reaction per user per comment |

`CommentReactionType` enum allow-lists values; clients cannot submit arbitrary strings.
Reacting again with the **same** type removes the reaction (toggle). Reacting with a
different type replaces it. Reactions are only allowed on **visible** comments whose
target is public. Aggregated counts are returned with each comment:
`reactions: {like: n, love: n, ...}`, `my_reaction: string|null`.

### Endpoints
| Method | Path | Access | Description |
|---|---|---|---|
| GET | `/api/v1/comments/{comment}/reactions` | public | Aggregated counts + my reaction |
| POST | `/api/v1/comments/{comment}/reactions` | auth | `{reaction}` toggle/set |
| DELETE | `/api/v1/comments/{comment}/reactions` | auth | Remove my reaction |

## 2. Category filters

The existing `categorizables` pivot is reused. `Media` and `Event` expose
`categories()` morph relations. Filters use **slug**, never client-supplied IDs or
table names.

| Method | Path | Description |
|---|---|---|
| GET | `/api/v1/timeline?category=worship` | Timeline limited to targets with that category |
| GET | `/api/v1/media?category=worship` | Published media in a category (public) |
| GET | `/api/v1/events?category=worship-night` | Events in a category (public) |
| GET | `/api/v1/events/{id}` | Event detail: name, description, times, venue, categories, comments |

`category` is validated against an existing slug; unknown slugs return an empty list
(not an error). Filter results still re-check publication/visibility.

## 3. Clients
- Mobile: category filter chips on Home; comment reaction bar in `CommentsList`;
  event detail screen with comments + categories.
- Web: category chips filter Home timeline; reaction buttons in `<Comments>`;
  `/events/[id]` detail page.

## 4. Verification
- Reaction toggle/replace works; counts correct; only public comments reactable.
- Category filter returns only matching public items; multiple categories per item.
- Event detail loads with categories and comments; no private data leaked.
