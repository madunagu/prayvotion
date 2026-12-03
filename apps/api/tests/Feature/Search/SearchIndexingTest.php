<?php

declare(strict_types=1);

namespace Tests\Feature\Search;

use App\Domain\Search\Contracts\SearchIndex;
use App\Domain\Search\Services\SearchIndexer;
use App\Enums\PublicationStatus;
use App\Enums\TranscriptSourceType;
use App\Models\Media;
use App\Models\SearchIndexOutbox;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SearchIndexingTest extends TestCase
{
    use RefreshDatabase;

    private function index(): SearchIndex
    {
        return app(SearchIndex::class);
    }

    private function indexName(string $domain): string
    {
        return (string) config("search.indexes.{$domain}");
    }

    public function test_only_published_media_and_current_transcript_segments_are_indexed(): void
    {
        $published = Media::factory()->published()->create(['title' => 'Published Song']);
        $draft = Media::factory()->create(['title' => 'Private Draft']);
        $indexer = new SearchIndexer($this->index());

        $indexer->indexMedia($published);
        $indexer->indexMedia($draft);

        $this->assertSame(1, $this->index()->documentCount($this->indexName('media')));
        $this->assertSame([], $this->index()->search($this->indexName('media'), 'private draft', [], 10));

        $transcript = Transcript::factory()->create([
            'media_id' => $published->getKey(),
            'source_type' => TranscriptSourceType::Machine,
            'is_current' => true,
        ]);
        TranscriptSegment::factory()->create([
            'transcript_id' => $transcript->getKey(),
            'media_id' => $published->getKey(),
            'text' => 'The Lord is my shepherd',
            'start_ms' => 1000,
            'end_ms' => 3000,
        ]);
        $indexer->indexTranscript($transcript->load('segments'));

        $this->assertSame(1, $this->index()->documentCount($this->indexName('transcript_segments')));
    }

    public function test_unpublish_removes_all_public_documents_for_media(): void
    {
        $media = Media::factory()->published()->create();
        $transcript = Transcript::factory()->create(['media_id' => $media->getKey(), 'is_current' => true]);
        $segment = TranscriptSegment::factory()->create([
            'transcript_id' => $transcript->getKey(),
            'media_id' => $media->getKey(),
        ]);
        $indexer = new SearchIndexer($this->index());
        $indexer->indexMedia($media);
        $indexer->indexTranscript($transcript->load('segments'));

        $this->assertGreaterThan(0, $this->index()->documentCount($this->indexName('media')));
        $this->assertGreaterThan(0, $this->index()->documentCount($this->indexName('transcript_segments')));

        $media->update(['publication_status' => PublicationStatus::Draft]);
        $indexer->removeMedia($media->getKey());

        $this->assertSame(0, $this->index()->documentCount($this->indexName('media')));
        $this->assertSame(0, $this->index()->documentCount($this->indexName('transcript_segments')));
    }

    public function test_outbox_consumer_is_idempotent(): void
    {
        $media = Media::factory()->published()->create(['title' => 'Outbox Song']);
        SearchIndexOutbox::query()->create([
            'event_type' => 'media.published',
            'aggregate_type' => 'media',
            'aggregate_id' => $media->getKey(),
            'payload' => ['media_id' => $media->getKey()],
            'status' => 'pending',
        ]);
        $indexer = new SearchIndexer($this->index());

        $this->assertSame(1, $indexer->consumeOutbox());
        $this->assertSame(1, $this->index()->documentCount($this->indexName('media')));
        $this->assertSame(0, $indexer->consumeOutbox(), 'Second run finds no pending events');
        $this->assertSame(1, $this->index()->documentCount($this->indexName('media')), 'No duplicate document');
    }

    public function test_rebuild_swaps_index_without_losing_public_documents(): void
    {
        Media::factory()->published()->create(['title' => 'Keep Me']);
        Media::factory()->create(['title' => 'Never Public']);
        $indexer = new SearchIndexer($this->index());

        $swapped = $indexer->rebuild('test');

        $this->assertStringEndsWith('test', $swapped);
        $this->assertSame(1, $this->index()->documentCount($this->indexName('media')), 'Alias resolves to new index');
    }
}
