# Search index rebuild & recovery (Phase 8)

## Model
- PostgreSQL is the source of truth; Meilisearch is a disposable, rebuildable projection.
- Laravel writes the publication state change and a `search_index_outbox` event in the
  **same transaction**. Consumers are idempotent and retry with backoff.
- Only approved/published media and the current transcript version enter public
  indexes. `GlobalSearchService` re-checks publication state in PostgreSQL on every
  result, so stale index entries and delayed deletions cannot leak private content.

## Indexes
`prayvotion_media`, `prayvotion_transcript_segments` (one document per timestamped
segment), plus minister/event/organisation/location directories (later slices).
Index settings (searchable/displayed/filterable attributes, synonyms, typo tolerance)
are version-controlled in `config/search.php` and `SearchAliasSeeder`.

## Commands
- `php artisan search:index-outbox` — consume pending outbox events (scheduled every
  minute; `--batch=N` to tune). Failed events retry with exponential backoff and are
  marked `failed` after 5 attempts for inspection.
- `php artisan search:rebuild` — build a fresh snapshot from PostgreSQL, then
  **atomically swap the alias**. The live index is never cleared before the
  replacement is ready. Rollback: re-run with the previous label.

## Recovery procedure
1. Confirm PostgreSQL is healthy and `media.publication_status` values are correct.
2. Run `php artisan search:rebuild` (creates `<index>_<timestamp>` and swaps).
3. Run `php artisan search:index-outbox` to replay any events scheduled during rebuild.
4. Spot-check `GET /api/v1/search?q=...` and confirm no private titles appear.

## Privacy tests to keep passing
- Unpublish/takedown removes media AND all its transcript segment documents.
- Stale transcript revisions are rejected during hydration even if a document lingers.
- Pending/rejected media never appears in public search (including indexing delays).
- Arbitrary filter expressions are rejected by `SearchRequest` validation; only an
  allow-listed set of filter fields is passed to the index.
- Meilisearch master key never reaches Flutter; it is server-side only.

## Environment note
No Meilisearch/Redis runtime is available here. `FakeSearchIndex` is bound behind the
`SearchIndex` interface and covers exact/alias/prefix/typo retrieval, ranking, outbox
idempotency and rebuild/swap in tests. A production Meilisearch adapter must be
bound and its edition/licence and task-lag behaviour verified before launch.
