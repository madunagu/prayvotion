<?php

declare(strict_types=1);

namespace Tests\Unit\Media;

use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\Services\ChunkResultMerger;
use App\Domain\Transcription\TranscriptionResult;
use Tests\TestCase;

class ChunkResultMergerTest extends TestCase
{
    public function test_chunk_relative_times_are_translated_to_canonical_timeline(): void
    {
        $chunks = [
            ['index' => 0, 'start_ms' => 0, 'end_ms' => 30_000],
            ['index' => 1, 'start_ms' => 28_000, 'end_ms' => 58_000],
        ];
        $results = [
            new TranscriptionResult('en', [new RawSegment(1_000, 2_000, 'first')]),
            new TranscriptionResult('en', [new RawSegment(1_000, 2_000, 'second')]),
        ];

        $merged = (new ChunkResultMerger)->merge($chunks, $results, 58_000);

        $this->assertSame('en', $merged->language);
        $this->assertCount(2, $merged->segments);
        $this->assertSame(1_000, $merged->segments[0]->startMs);
        $this->assertSame(29_000, $merged->segments[1]->startMs, '28s chunk offset + 1s segment = 29s');
    }

    public function test_duplicate_overlap_text_is_deduplicated(): void
    {
        $chunks = [
            ['index' => 0, 'start_ms' => 0, 'end_ms' => 30_000],
            ['index' => 1, 'start_ms' => 28_000, 'end_ms' => 50_000],
        ];
        $results = [
            new TranscriptionResult('en', [new RawSegment(28_000, 30_000, 'overlap phrase')]),
            new TranscriptionResult('en', [new RawSegment(0, 3_000, 'overlap phrase')]),
        ];

        $merged = (new ChunkResultMerger)->merge($chunks, $results, 50_000);

        $this->assertCount(1, $merged->segments, 'Same text across overlap is merged into one');
        $this->assertSame(28_000, $merged->segments[0]->startMs);
        $this->assertSame(31_000, $merged->segments[0]->endMs);
    }

    public function test_segments_are_clamped_to_media_duration(): void
    {
        $chunks = [['index' => 0, 'start_ms' => 0, 'end_ms' => 10_000]];
        $results = [new TranscriptionResult('en', [new RawSegment(9_000, 15_000, 'tail')])];

        $merged = (new ChunkResultMerger)->merge($chunks, $results, 10_000);

        $this->assertSame(9_000, $merged->segments[0]->startMs);
        $this->assertSame(10_000, $merged->segments[0]->endMs);
    }
}
