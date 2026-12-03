# ADR-0004: Meilisearch Community Edition with application-owned outbox

- Status: accepted (design), runtime verification pending
- Date: 2026-11-17
- Related: plan.md §10, Phase 8

## Context
Search must be self-hosted, free for commercial use, rebuildable, and must never leak
unapproved content. Meilisearch Community Edition is MIT-licensed and free to
self-host; Cloud and Enterprise features are optional/not assumed.

## Options
1. Laravel Scout `Searchable` on every model — convenient but would let arbitrary
   saves publish drafts and bypass editorial rules.
2. Application-owned `SearchIndexer` + durable outbox, using Scout/Meilisearch SDK
   behind that boundary — explicit control over what becomes public.

## Decision
Use **option 2**. Public indexing happens only on publication transitions via a
transactional outbox; idempotent queued jobs upsert/delete documents. PostgreSQL is
re-authoritative on every public search result. Keep master key server-side only.
Index settings, synonyms and alias vocabulary are version-controlled.

## Consequences
+ No accidental draft publication; durable consistency via outbox + reconciliation.
- More code than naive Scout; requires rebuild/swap runbook and lag monitoring.

## Test evidence
None at runtime (Meilisearch unavailable here). Design follows plan.md §10.1–10.5.

## Revisit conditions
Measured relevance/latency, edition/licence matrix changes, evidence for semantic search.
