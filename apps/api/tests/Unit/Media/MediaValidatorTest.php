<?php

declare(strict_types=1);

namespace Tests\Unit\Media;

use App\Domain\Media\Services\MediaValidator;
use App\Domain\Media\Services\ProbeResult;
use RuntimeException;
use Tests\TestCase;

class MediaValidatorTest extends TestCase
{
    private function validator(): MediaValidator
    {
        return new MediaValidator(maxDurationMs: 3_600_000, maxSizeBytes: 1_000_000_000, maxStreams: 10, maxDimension: 4096);
    }

    public function test_valid_video_passes(): void
    {
        $probe = new ProbeResult('mov,mp4', 60_000, 5_000_000, ['aac'], ['h264'], 2, width: 1280, height: 720, audioCodec: 'aac');

        $this->validator()->validate($probe, 'video');
        $this->assertTrue(true);
    }

    public function test_excessive_stream_count_is_rejected(): void
    {
        $probe = new ProbeResult('mov,mp4', 60_000, 5_000_000, ['aac'], ['h264'], 50, audioCodec: 'aac');

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('Too many streams');
        $this->validator()->validate($probe, 'video');
    }

    public function test_video_without_video_stream_is_rejected(): void
    {
        $probe = new ProbeResult('mp3', 60_000, 5_000_000, ['mp3'], [], 1, audioCodec: 'mp3');

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('No video stream');
        $this->validator()->validate($probe, 'video');
    }

    public function test_excessive_duration_is_rejected(): void
    {
        $probe = new ProbeResult('mp3', 7_200_000, 5_000_000, ['mp3'], [], 1, audioCodec: 'mp3');

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('Duration');
        $this->validator()->validate($probe, 'audio');
    }

    public function test_oversized_dimensions_are_rejected(): void
    {
        $probe = new ProbeResult('mov,mp4', 60_000, 5_000_000, ['aac'], ['h264'], 2, width: 8000, height: 4000, audioCodec: 'aac');

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('width');
        $this->validator()->validate($probe, 'video');
    }
}
