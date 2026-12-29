# People hierarchy schema

Every content surface that involves people is an **ordered list of people with
labelled roles**. One canonical person model (`artists`, shown in the app as
*Ministers*) is reused everywhere; nothing keeps a parallel people list.

## The three hierarchies

| Hierarchy | Owner | Pivot | Ordered by | Role fields |
|---|---|---|---|---|
| **Media people** — ministers/singers on a track | `media` | `media_artists` | `display_order` asc | `contribution_role` (machine key, e.g. `lead_vocalist`), `role_label` (display, e.g. "Lead Vocalist") |
| **Featured at events** — people featured at an event | `events` | `event_artists` | `display_order` asc | `role`, `role_label` |
| **Church team** — team of a church/organisation | `organisations` | `organisation_artists` | `display_order` asc | `role`, `role_label` |

Every hierarchy entry is the same shape everywhere:

```json
{ "id": "01…", "name": "Ada Minister", "role": "lead_vocalist", "role_label": "Lead Vocalist", "display_order": 0 }
```

`display_order` decides position (0 = first/headliner). `role_label` is what
the UI shows; `role` is the stable machine key for filtering. List position
in an editor payload becomes `display_order`.

## Canonical person profile

`GET /api/v1/catalogue/artists/{id}/profile` aggregates **everything linked
to one minister**:

```json
{
  "id": "…", "name": "…", "description": "…", "aliases": ["…"],
  "counts": { "media": 12, "events_featured": 3, "church_teams": 1 },
  "following": false,
  "media": [
    { "id": "…", "title": "…", "media_type": "audio", "role": "lead_vocalist",
      "role_label": "Lead Vocalist", "display_order": 0,
      "artists": [ /* ordered people on this track */ ] }
  ],
  "events": [
    { "id": "…", "name": "…", "starts_at": "…", "role": "lead_worshipper",
      "role_label": "Lead Worshipper", "display_order": 0 }
  ],
  "organisations": [
    { "id": "…", "name": "Grace Assembly", "role": "worship_leader",
      "role_label": "Worship Leader", "display_order": 0 }
  ]
}
```

Rules:

- Only **published** media is returned — drafts/pending media never leak
  through a person profile (same public-only rule as search/playback).
- Browsing a minister shows Songs/Videos (with the person's track role),
  Featured-at events, and Church teams, each in hierarchy order.
- Media and event detail expose the same ordered `artists` list (plus
  `featured` alias on events); media also keeps `artist_names: string[]`
  for simple display.

## Writes (catalogue editors only)

All writes require `manage.catalogue` and are server-authorised
(plan §2.2 — clients never set approval/publication state):

| Endpoint | Effect |
|---|---|
| `PUT /api/v1/media/{media}/artists/order` | Replace track people list |
| `PUT /api/v1/events/{event}/artists/order` | Replace featured list |
| `DELETE /api/v1/events/{event}/artists/{artist}` | Unfeature a minister |
| `PUT /api/v1/organisations/{organisation}/artists/order` | Replace church team |
| `DELETE /api/v1/organisations/{organisation}/artists/{artist}` | Remove from team |

Payload (all three): `{ "people": [{ "artist_id": "…", "role": "…", "role_label": "…" }, …] }`
— position becomes `display_order`; sync is atomic.

## Uploads: hierarchy through the draft

During upload editing the uploader confirms people as **entity candidates**
on the submission draft (with `role`, `role_label`, `display_order`).
Admin approval applies confirmed candidates **atomically with publication**:
the confirmed list becomes the track's `media_artists` hierarchy. Candidates
without a catalogue id are never auto-created (no silent duplicates);
unconfirmed suggestions stay unlinked.

## Clients

- **Mobile:** `HierarchyPerson` (ordered parse), *Ministers* directory taps
  open the canonical profile; *Media detail* shows "People on this track"
  (tappable → minister profile); *Event detail* "Featuring" rows tap through
  to the minister. Backwards-compatible: plain-string artist payloads still
  parse.
- **Web:** `HierarchyPerson`/`MinisterProfile` types; `/ministers` links to
  `/ministers/[id]` (Songs, Featured events, Church teams, follow toggle);
  media/event pages render the same ordered people sections.
