<?php

declare(strict_types=1);

namespace Tests\Feature\Search;

use App\Domain\Search\Contracts\SearchIndex;
use App\Domain\Search\Services\GlobalSearchService;
use App\Domain\Search\Services\SearchIndexer;
use App\Enums\PublicationStatus;
use App\Enums\TranscriptSourceType;
use App\Models\Media;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use Database\Seeders\SearchAliasSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class GlobalSearchTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(SearchAliasSeeder::class);
    }

    /** @return array{0: GlobalSearchService, 1: SearchIndexer} */
    private function services(): array
    {
        /** @var SearchIndex $index */
        $index = app(SearchIndex::class);

        return [app(GlobalSearchService::class), new SearchIndexer($index)];
    }

    public function test_exact_title_ranks_above_approximate_match(): void
    {
        $exact = Media::factory()->published()->create(['title' => 'Shepherd']);
        $approx = Media::factory()->published()->create(['title' => "Sheperd's Song"]);
        [$search, $indexer] = $this->services();
        $indexer->indexMedia($exact);
        $indexer->indexMedia($approx);

        $results = $search->search('shepherd');

        $this->assertSame($exact->getKey(), $results[0]->id);
        $this->assertSame('exact', $results[0]->matchType);
    }

    public function test_curated_alias_recovers_typo_without_rewriting_transcript(): void
    {
        $media = Media::factory()->published()->create(['title' => 'The Shepherd Psalm']);
        $transcript = Transcript::factory()->create([
            'media_id' => $media->getKey(),
            'source_type' => TranscriptSourceType::Machine,
            'is_current' => true,
        ]);
        $segment = TranscriptSegment::factory()->create([
            'transcript_id' => $transcript->getKey(),
            'media_id' => $media->getKey(),
            'text' => 'The Lord is my shepherd',
            'start_ms' => 125000,
            'end_ms' => 129500,
        ]);
        [$search, $indexer] = $this->services();
        $indexer->indexTranscript($transcript->load('segments'));

        $this->assertSame('The Lord is my shepherd', $segment->fresh()->text, 'Canonical text unchanged');

        $results = $search->search('sheperd', 'lyrics');

        $this->assertNotEmpty($results);
        $this->assertSame('transcript_segment', $results[0]->type);
        $this->assertSame(125000, $results[0]->startMs);
        $this->assertSame($segment->getKey(), $results[0]->segmentId);
        $this->assertSame(1, $results[0]->transcriptVersion);
    }

    public function test_public_search_never_returns_unapproved_media(): void
    {
        $private = Media::factory()->create(['title' => 'Secret Sermon', 'publication_status' => PublicationStatus::Draft]);
        [$search, $indexer] = $this->services();
        // Even if a stale index entry exists, hydration must reject it.
        /** @var SearchIndex $index */
        $index = app(SearchIndex::class);
        $index->upsert((string) config('search.indexes.media'), [$indexer->mediaDocument($private)]);
        // mediaDocument is built from the draft title but the index is public-only;
        // simulate a stale/leaked entry by forcing an upsert (defence in depth test).

        $results = $search->search('secret');

        $this->assertSame([], $results);
    }

    public function test_api_validates_query_and_filters(): void
    {
        $this->getJson('/api/v1/search?q=a')->assertStatus(422);
        $this->getJson('/api/v1/search?q=valid&scope=bogus')->assertStatus(422);
        $this->getJson('/api/v1/search?q=valid&segment_type=drop table')->assertStatus(422);
        $this->getJson('/api/v1/search?q=valid')->assertOk();
    }

    public function test_api_returns_timestamp_fields_for_transcript_hits(): void
    {
        $media = Media::factory()->published()->create(['title' => 'Timestamped']);
        $transcript = Transcript::factory()->create([
            'media_id' => $media->getKey(),
            'source_type' => TranscriptSourceType::Machine,
            'is_current' => true,
        ]);
        TranscriptSegment::factory()->create([
            'transcript_id' => $transcript->getKey(),
            'media_id' => $media->getKey(),
            'text' => 'resurrection power',
            'start_ms' => 42000,
            'end_ms' => 45000,
        ]);
        [, $indexer] = $this->services();
        $indexer->indexTranscript($transcript->load('segments'));

        $this->getJson('/api/v1/search?q=resurrection&scope=lyrics')
            ->assertOk()
            ->assertJsonPath('data.0.type', 'transcript_segment')
            ->assertJsonPath('data.0.start_ms', 42000)
            ->assertJsonPath('data.0.end_ms', 45000);
    }

    public function test_stale_transcript_version_is_rejected(): void
    {
        $media = Media::factory()->published()->create();
        $old = Transcript::factory()->create([
            'media_id' => $media->getKey(),
            'is_current' => false,
            'version_number' => 1,
        ]);
        $segment = TranscriptSegment::factory()->create([
            'transcript_id' => $old->getKey(),
            'media_id' => $media->getKey(),
            'text' => 'old words',
        ]);
        [$search, $indexer] = $this->services();
        $indexer->removeTranscriptDocuments($old->getKey());
        // Force a stale entry directly to verify hydration re-check.
        /** @var SearchIndex $index */
        $index = app(SearchIndex::class);
        $index->upsert((string) config('search.indexes.transcript_segments'), [[
            'id' => $segment->getKey(),
            'media_id' => $media->getKey(),
            'text' => 'old words',
        ]]);

        $this->assertSame([], $search->search('old words', 'lyrics'));
    }
}
