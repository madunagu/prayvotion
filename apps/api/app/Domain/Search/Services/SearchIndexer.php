<?php

declare(strict_types=1);

namespace App\Domain\Search\Services;

use App\Domain\Search\Contracts\SearchIndex;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\SearchIndexOutbox;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use Illuminate\Database\Eloquent\Collection;

/**
 * Application-owned indexing boundary. Only approved/published records enter public
 * indexes; PostgreSQL remains authoritative for publication state and text.
 */
final class SearchIndexer
{
    public function __construct(private readonly SearchIndex $index) {}

    /** @return array<string, mixed> */
    public function mediaDocument(Media $media): array
    {
        return [
            'id' => $media->getKey(),
            'title' => $media->title,
            'description' => $media->description ?? '',
            'artist_names' => $media->artists()->pluck('name')->values()->all(),
            'event_names' => $media->events()->pluck('name')->values()->all(),
            'organisation_names' => $media->organisations()->pluck('name')->values()->all(),
            'language' => $media->primary_language ?? 'en',
            'published_at' => $media->published_at?->toISOString(),
            'publication_status' => $media->publication_status->value,
        ];
    }

    public function indexMedia(Media $media): void
    {
        if ($media->publication_status !== PublicationStatus::Published) {
            $this->removeMedia($media->getKey());

            return;
        }

        $this->index->upsert($this->indexName('media'), [$this->mediaDocument($media)]);
    }

    /** Indexes only the CURRENT accepted transcript version, one document per segment. */
    public function indexTranscript(Transcript $transcript): void
    {
        /** @var Media $media */
        $media = $transcript->media;
        if ($media->publication_status !== PublicationStatus::Published || ! $transcript->is_current) {
            $this->removeTranscriptDocuments($transcript->getKey());

            return;
        }

        /** @var Collection<int, TranscriptSegment> $segments */
        $segments = $transcript->segments;
        $documents = $segments->map(fn (TranscriptSegment $segment): array => [
            'id' => $segment->getKey(),
            'media_id' => $media->getKey(),
            'transcript_id' => $transcript->getKey(),
            'transcript_version' => $transcript->version_number,
            'text' => $segment->text,
            'search_aliases' => $this->aliasesFor($segment->text),
            'language' => $transcript->language ?? 'en',
            'segment_type' => $segment->segment_type->value,
            'start_ms' => $segment->start_ms,
            'end_ms' => $segment->end_ms,
            'media_title' => $media->title,
            'minister_names' => $media->artists()->pluck('name')->values()->all(),
        ])->all();

        $this->index->upsert($this->indexName('transcript_segments'), $documents);
    }

    /** Remove ALL public documents for a media (unpublish/takedown/stale versions). */
    public function removeMedia(string $mediaId): void
    {
        $this->index->delete($this->indexName('media'), [$mediaId]);

        $segmentIds = TranscriptSegment::query()->where('media_id', $mediaId)->pluck('id')->all();
        $this->index->delete($this->indexName('transcript_segments'), $segmentIds);
    }

    public function removeTranscriptDocuments(string $transcriptId): void
    {
        $ids = TranscriptSegment::query()->where('transcript_id', $transcriptId)->pluck('id')->all();
        $this->index->delete($this->indexName('transcript_segments'), $ids);
    }

    /** Idempotent outbox consumer. Failed events are retried with bounded backoff. */
    public function consumeOutbox(int $batch = 20): int
    {
        $events = SearchIndexOutbox::query()
            ->where('status', 'pending')
            ->where(function ($query): void {
                $query->whereNull('available_at')->orWhere('available_at', '<=', now());
            })
            ->orderBy('created_at')
            ->limit($batch)
            ->get();

        foreach ($events as $event) {
            try {
                match ($event->event_type) {
                    'media.published' => $this->publishFromPayload($event->payload ?? []),
                    'media.unpublished' => $this->removeMedia((string) ($event->payload['media_id'] ?? $event->aggregate_id)),
                    default => null,
                };
                $event->update(['status' => 'done', 'processed_at' => now(), 'last_error' => null]);
            } catch (\Throwable $exception) {
                $event->update([
                    'status' => $event->attempts >= 5 ? 'failed' : 'pending',
                    'attempts' => $event->attempts + 1,
                    'last_error' => mb_substr($exception->getMessage(), 0, 255),
                    'available_at' => now()->addMinutes(2 ** min($event->attempts, 5)),
                ]);
            }
        }

        return $events->count();
    }

    /** Rebuild a fresh index, then atomically swap the alias (no public outage). */
    public function rebuild(string $label): string
    {
        $fresh = $this->indexName('media').'_'.$label;
        $segmentsFresh = $this->indexName('transcript_segments').'_'.$label;
        $this->index->createIndex($fresh);
        $this->index->createIndex($segmentsFresh);

        foreach (Media::query()->where('publication_status', PublicationStatus::Published)->cursor() as $media) {
            $this->index->upsert($fresh, [
                $this->mediaDocument($media),
            ]);
        }
        foreach (Transcript::query()->where('is_current', true)->cursor() as $transcript) {
            /** @var Transcript $transcript */
            /** @var Media $media */
            $media = $transcript->media;
            if ($media->publication_status !== PublicationStatus::Published) {
                continue;
            }
            /** @var Collection<int, TranscriptSegment> $segments */
            $segments = $transcript->segments;
            foreach ($segments as $segment) {
                $this->index->upsert($segmentsFresh, [[
                    'id' => $segment->getKey(),
                    'media_id' => $transcript->media_id,
                    'transcript_id' => $transcript->getKey(),
                    'transcript_version' => $transcript->version_number,
                    'text' => $segment->text,
                    'search_aliases' => $this->aliasesFor($segment->text),
                    'language' => $transcript->language ?? 'en',
                    'segment_type' => $segment->segment_type->value,
                    'start_ms' => $segment->start_ms,
                    'end_ms' => $segment->end_ms,
                    'media_title' => $media->title,
                    'minister_names' => [],
                ]]);
            }
        }

        $this->index->swap($this->indexName('media'), $fresh);
        $this->index->swap($this->indexName('transcript_segments'), $segmentsFresh);

        return $fresh;
    }

    private function publishFromPayload(array $payload): void
    {
        $submissionId = $payload['submission_id'] ?? null;
        $mediaId = $submissionId
            ? MediaSubmission::findOrFail($submissionId)->media_id
            : (string) ($payload['media_id'] ?? '');
        $media = Media::findOrFail($mediaId);
        $this->indexMedia($media);
        /** @var Transcript|null $current */
        $current = $media->transcripts()->where('is_current', true)->first();
        if ($current !== null) {
            $this->indexTranscript($current);
        }
    }

    /** @return list<string> */
    private function aliasesFor(string $text): array
    {
        if (config('search.phonetic_enabled', true) !== true) {
            return [];
        }

        return []; // Curated aliases are attached during transcription import in a later pass.
    }

    private function indexName(string $domain): string
    {
        return (string) config("search.indexes.{$domain}", $domain);
    }
}
