<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Services;

/** Splits long recordings into bounded chunks with overlap; keeps canonical offsets. */
final class ChunkPlanner
{
    public function __construct(
        private readonly int $chunkMs = 30_000,
        private readonly int $overlapMs = 2_000,
    ) {}

    /** @return list<array{index: int, start_ms: int, end_ms: int}> */
    public function plan(int $durationMs): array
    {
        if ($durationMs <= 0) {
            return [];
        }
        if ($durationMs <= $this->chunkMs) {
            return [['index' => 0, 'start_ms' => 0, 'end_ms' => $durationMs]];
        }

        $chunks = [];
        $start = 0;
        $index = 0;
        $step = $this->chunkMs - $this->overlapMs;

        while ($start < $durationMs) {
            $end = min($start + $this->chunkMs, $durationMs);
            $chunks[] = ['index' => $index, 'start_ms' => $start, 'end_ms' => $end];
            if ($end >= $durationMs) {
                break;
            }
            $start += $step;
            $index++;
        }

        return $chunks;
    }
}
