<?php

declare(strict_types=1);

namespace Tests\Feature\Media;

use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\Services\TranscriptVersioner;
use App\Enums\TranscriptSourceType;
use App\Models\Media;
use App\Models\Transcript;
use Illuminate\Foundation\Testing\RefreshDatabase;
use RuntimeException;
use Tests\TestCase;

class TranscriptVersioningTest extends TestCase
{
    use RefreshDatabase;

    public function test_correction_creates_new_version_without_mutating_raw_machine_output(): void
    {
        $media = Media::factory()->create();
        $versioner = new TranscriptVersioner;

        $raw = $versioner->createMachineVersion(
            $media->getKey(),
            'en',
            'faster-whisper',
            'small-v1',
            ['beam' => 5],
        );
        $versioner->storeSegments($raw, [
            new RawSegment(0, 1000, 'machine text', 0.8, 'speech'),
        ], 60_000);

        $corrected = $versioner->createCorrection($raw, 'user-1', [
            ['start_ms' => 0, 'end_ms' => 1000, 'text' => 'corrected text', 'segment_type' => 'sung_lyric'],
        ]);

        $this->assertSame(2, $corrected->version_number);
        $this->assertTrue($corrected->is_current);
        $this->assertSame($raw->getKey(), $corrected->source_transcript_id);
        $this->assertSame(TranscriptSourceType::Uploader, $corrected->source_type);

        $raw->refresh();
        $this->assertFalse($raw->is_current, 'Raw version is no longer current');
        $this->assertSame('machine text', $raw->segments()->first()->text, 'Raw machine text is immutable');
        $this->assertSame('corrected text', $corrected->segments()->first()->text);
        $this->assertSame('sung_lyric', $corrected->segments()->first()->segment_type->value);
        $this->assertSame(1, Transcript::query()->where('media_id', $media->getKey())->where('is_current', true)->count());
    }

    public function test_machine_versions_increment_and_only_one_is_current(): void
    {
        $media = Media::factory()->create();
        $versioner = new TranscriptVersioner;

        $v1 = $versioner->createMachineVersion($media->getKey(), 'en', 'm', '1', []);
        $v2 = $versioner->createMachineVersion($media->getKey(), 'en', 'm', '1', []);

        $this->assertSame(1, $v1->version_number);
        $this->assertSame(2, $v2->version_number);
        $this->assertFalse($v1->fresh()->is_current);
        $this->assertTrue($v2->fresh()->is_current);
    }

    public function test_invalid_segment_timing_is_rejected(): void
    {
        $media = Media::factory()->create();
        $versioner = new TranscriptVersioner;
        $raw = $versioner->createMachineVersion($media->getKey(), 'en', 'm', '1', []);

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('Invalid transcript segment timing');
        $versioner->createCorrection($raw, 'user-1', [
            ['start_ms' => 1000, 'end_ms' => 500, 'text' => 'bad'],
        ]);
    }

    public function test_segment_beyond_media_duration_is_rejected(): void
    {
        $media = Media::factory()->create();
        $versioner = new TranscriptVersioner;
        $raw = $versioner->createMachineVersion($media->getKey(), 'en', 'm', '1', []);

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('exceeds media duration');
        $versioner->storeSegments($raw, [
            new RawSegment(0, 70_000, 'too long'),
        ], 60_000);
    }
}
