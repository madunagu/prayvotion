<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Services;

use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\TranscriptionResult;

/** Converts chunk-relative timestamps to the canonical timeline and deduplicates overlap. */
final class ChunkResultMerger
{
    /**
     * @param  list<array{index: int, start_ms: int, end_ms: int}>  $chunks
     * @param  list<TranscriptionResult>  $results  parallel to $chunks
     */
    public function merge(array $chunks, array $results, int $durationMs): TranscriptionResult
    {
        $language = $results[0]->language ?? 'unknown';
        $all = [];

        foreach ($chunks as $i => $chunk) {
            $offset = $chunk['start_ms'];
            foreach ($results[$i]->segments as $segment) {
                $start = $segment->startMs + $offset;
                $end = $segment->endMs + $offset;

                // Clamp to the canonical media duration (tolerance for VFR streams).
                $start = max(0, min($start, $durationMs));
                $end = max($start, min($end, $durationMs));

                if ($end <= $start) {
                    continue;
                }

                $all[] = new RawSegment(
                    $start,
                    $end,
                    $segment->text,
                    $segment->confidence,
                    $segment->segmentType,
                );
            }
        }

        // Sort by timeline and drop overlapping duplicates from chunk boundaries.
        usort($all, static fn (RawSegment $a, RawSegment $b): int => $a->startMs <=> $b->startMs);

        $merged = [];
        /** @var RawSegment|null $previous */
        $previous = null;
        foreach ($all as $segment) {
            if ($previous !== null) {
                $overlap = $previous->endMs - $segment->startMs;
                $sameText = mb_strtolower(trim($previous->text)) === mb_strtolower(trim($segment->text));
                // In the overlap region, prefer the later (more complete) result only
                // when it is a duplicate of the previous text; otherwise keep both.
                if ($overlap > 0 && $sameText) {
                    $previous = new RawSegment(
                        $previous->startMs,
                        max($previous->endMs, $segment->endMs),
                        mb_strlen($segment->text) > mb_strlen($previous->text) ? $segment->text : $previous->text,
                        $segment->confidence ?? $previous->confidence,
                        $segment->segmentType,
                    );
                    $merged[count($merged) - 1] = $previous;

                    continue;
                }
            }
            $merged[] = $segment;
            $previous = $segment;
        }

        return new TranscriptionResult($language, $merged);
    }
}
