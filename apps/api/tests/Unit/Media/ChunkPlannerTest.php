<?php

declare(strict_types=1);

namespace Tests\Unit\Media;

use App\Domain\Transcription\Services\ChunkPlanner;
use Tests\TestCase;

class ChunkPlannerTest extends TestCase
{
    public function test_short_recording_is_one_chunk(): void
    {
        $chunks = (new ChunkPlanner(30_000, 2_000))->plan(10_000);

        $this->assertSame([['index' => 0, 'start_ms' => 0, 'end_ms' => 10_000]], $chunks);
    }

    public function test_long_recording_uses_overlap_and_keeps_canonical_offsets(): void
    {
        $chunks = (new ChunkPlanner(30_000, 2_000))->plan(70_000);

        $this->assertSame(0, $chunks[0]['start_ms']);
        $this->assertSame(30_000, $chunks[0]['end_ms']);
        $this->assertSame(28_000, $chunks[1]['start_ms'], 'Second chunk starts before first ends (overlap)');
        $this->assertSame(58_000, $chunks[1]['end_ms']);
        $this->assertSame(56_000, $chunks[2]['start_ms']);
        $this->assertSame(70_000, $chunks[2]['end_ms'], 'Final chunk ends at canonical duration');

        // Every offset is the actual start of its chunk (what we add to segment times).
        foreach ($chunks as $index => $chunk) {
            $this->assertSame($index, $chunk['index']);
            $this->assertGreaterThan(0, $chunk['end_ms'] - $chunk['start_ms']);
        }
    }

    public function test_zero_duration_yields_no_chunks(): void
    {
        $this->assertSame([], (new ChunkPlanner)->plan(0));
    }
}
