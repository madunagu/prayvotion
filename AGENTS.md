# Agent rules — Prayvotion streaming platform

These rules govern all work in this repository. Read `plan.md` before making
changes. Follow the architecture and domain boundaries defined there.

## Architecture & domain boundaries
- Follow the architecture and domain boundaries in `plan.md`.
- Keep the mobile app feature-first and layered; keep business rules out of widgets.
- Keep Laravel organised by domain (Identity, Catalogue, Media, Editorial,
  Transcription, Discovery, Playback, Library, Downloads, Administration).
- PostgreSQL is the source of truth; object storage holds binaries; Meilisearch is a
  disposable derived index; Redis is ephemeral; Flutter SQLite is a local cache.

## Dependencies & cost
- Do not introduce paid third-party dependencies where a suitable self-hosted
  open-source option exists.
- External services (transcription, search, storage) must be optional adapters, not
  hard dependencies.
- Pin package versions after compatibility testing; do not assume latest versions
  are mutually compatible.

## Privacy & publication safety
- Do not expose private uploads through public storage URLs.
- Do not return unapproved media from public APIs, feeds, search indexes or playback
  endpoints.
- Pending/private media must never appear in public search — including during
  indexing delays and deletion retries. Public APIs re-check publication state in
  PostgreSQL even though indexes are public-only.

## Authorization (server-side)
- Enforce authorization in Laravel policies/services, not only in Flutter UI.
- Never trust client-supplied role names, approval status, storage paths, media
  duration or processing state.
- Only Super Admin may grant/revoke admin roles. Admins must not approve their own
  submissions. Protect the final active Super Admin from removal/demotion.

## Data integrity
- Use database transactions for multi-record editorial and permission changes.
- Use idempotent background jobs with explicit retry/failure handling and
  correlation IDs.
- Keep original uploaded files immutable and private.
- Do not create separate unrelated audio and video identities for the same recording.
- Preserve playback position and queue state when changing playback mode or quality.
- Do not recreate the native player for a rendition change unless the platform
  implementation requires it and the behaviour is covered by tests.

## Platform & code hygiene
- Keep platform-specific native code isolated behind Flutter interfaces
  (`UnifiedMediaPlayer`).
- Do not commit secrets, local media, generated binaries, model weights or
  production data.
- Add migrations, factories, seeders and tests for database changes.
- Use UTC for persisted timestamps and convert to local time in the UI.
- Document operational requirements for every new worker or infrastructure service.

## Definition of done (per plan §2.3)
A feature is done only when acceptance criteria are met, server-side authorization is
enforced, loading/empty/error/retry states are handled, accessibility and responsive
layouts are considered, relevant automated tests exist, API contracts and developer
docs are updated, logs expose no secrets/private URLs/sensitive data, and no unrelated
regressions are introduced.

## Working method (per plan §2.1)
Implement incrementally in bounded vertical slices. Do not generate the whole app in
one pass. For each slice: inspect the repo, identify the phase/acceptance criteria,
write a checklist, implement, add tests, run format/static analysis/tests, and report
files changed, commands run, test outcomes, known limitations and the next task.
Never silently skip failing tests. Do not invent external API credentials or claim an
integration works without testing it. Prefer small, reviewable changes.

## Progress tracking
Maintain `PROGRESS.md` with status markers and a dated progress log. Mark items done
only when their acceptance criteria and tests pass; mark environment-blocked items
`[!]` with a reason.
