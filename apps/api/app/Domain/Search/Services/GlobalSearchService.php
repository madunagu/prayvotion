<?php

declare(strict_types=1);

namespace App\Domain\Search\Services;

use App\Domain\Search\Contracts\SearchIndex;
use App\Domain\Search\SearchResult;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\Transcript;
use App\Models\TranscriptSegment;

/**
 * Validates input, searches relevant indexes, merges/deduplicates/ranks, hydrates
 * canonical records from PostgreSQL and RE-CHECKS publication state on every result.
 * Search hits are untrusted candidate IDs, never authorisation grants (plan §10.4).
 */
final class GlobalSearchService
{
    public function __construct(
        private readonly SearchIndex $index,
        private readonly SearchQueryNormalizer $normalizer,
    ) {}

    /** @return list<SearchResult> */
    public function search(string $query, string $scope = 'all', array $filters = [], int $limit = 20): array
    {
        $variants = $this->normalizer->variants($query, (string) ($filters['language'] ?? 'en'));
        if ($variants === []) {
            return [];
        }

        $wanted = $this->resolveIndexes($scope);
        $hits = [];

        foreach ($wanted as $domain) {
            foreach ($variants as $variant) {
                foreach ($this->index->search($this->indexName($domain), $variant, $this->filtersFor($domain, $filters), $limit * 2) as $hit) {
                    $key = $domain.':'.$hit->id;
                    if (! isset($hits[$key]) || $hit->score > $hits[$key]->score) {
                        $hits[$key] = $hit;
                    }
                }
            }
        }

        $results = [];
        foreach ($hits as $key => $hit) {
            $domain = strstr($key, ':', true);
            $result = $domain === 'transcript_segments'
                ? $this->hydrateSegment($hit->document, $hit->score, $hit->matchType)
                : $this->hydrateMedia($hit->document, $hit->score, $hit->matchType);

            if ($result !== null) {
                $results[] = $result;
            }
        }

        // Exact matches outrank approximate; recency is only a tie-breaker.
        usort($results, static function (SearchResult $a, SearchResult $b): int {
            if ($a->score !== $b->score) {
                return $b->score <=> $a->score;
            }

            return strcmp($b->id, $a->id);
        });

        return array_slice($results, 0, $limit);
    }

    /** @return list<string> */
    private function resolveIndexes(string $scope): array
    {
        return match ($scope) {
            'media' => ['media'],
            'lyrics' => ['transcript_segments'],
            default => ['media', 'transcript_segments'],
        };
    }

    /** @param array<string, mixed> $filters @return array<string, mixed> */
    private function filtersFor(string $domain, array $filters): array
    {
        $allowed = ['language', 'segment_type', 'media_id'];
        $out = [];
        foreach ($allowed as $field) {
            if (isset($filters[$field])) {
                $out[$field] = $filters[$field];
            }
        }

        return $out;
    }

    /** @param array<string, mixed> $document */
    private function hydrateMedia(array $document, float $score, string $matchType): ?SearchResult
    {
        // Re-check publication state in PostgreSQL against stale index entries.
        $media = Media::query()->find($document['id'] ?? '');
        if ($media === null || $media->publication_status !== PublicationStatus::Published) {
            return null;
        }

        return new SearchResult(
            'media',
            $media->getKey(),
            $media->title,
            $media->description,
            $matchType,
            $score,
            extra: ['media_type' => $media->media_type],
        );
    }

    /** @param array<string, mixed> $document */
    private function hydrateSegment(array $document, float $score, string $matchType): ?SearchResult
    {
        $media = Media::query()->find($document['media_id'] ?? '');
        if ($media === null || $media->publication_status !== PublicationStatus::Published) {
            return null;
        }

        /** @var TranscriptSegment|null $segment */
        $segment = TranscriptSegment::query()->find($document['id'] ?? '');
        if ($segment === null || $segment->media_id !== $media->getKey()) {
            return null;
        }
        // Reject stale transcript revisions: the segment must belong to the current one.
        /** @var Transcript|null $current */
        $current = $media->transcripts()->where('is_current', true)->first();
        if ($current === null || $segment->transcript_id !== $current->getKey()) {
            return null;
        }

        return new SearchResult(
            'transcript_segment',
            $media->getKey(),
            (string) ($document['media_title'] ?? $media->title),
            $this->excerpt($segment->text),
            $matchType,
            $score,
            $segment->start_ms,
            $segment->end_ms,
            $current->version_number,
            $segment->getKey(),
            $current->language,
        );
    }

    private function excerpt(string $text): string
    {
        $limit = (int) config('search.excerpt_chars', 160);

        return mb_strlen($text) > $limit ? mb_substr($text, 0, $limit).'…' : $text;
    }

    private function indexName(string $domain): string
    {
        return (string) config("search.indexes.{$domain}", $domain);
    }
}
