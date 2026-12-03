<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use RuntimeException;

/** Validates probed media against policy; rejects resource-exhaustion inputs. */
final class MediaValidator
{
    public function __construct(
        private readonly int $maxDurationMs,
        private readonly int $maxSizeBytes,
        private readonly int $maxStreams,
        private readonly int $maxDimension,
    ) {}

    public function validate(ProbeResult $probe, string $intendedType): void
    {
        if ($probe->streamCount > $this->maxStreams) {
            throw new RuntimeException('Too many streams.');
        }
        if ($probe->durationMs <= 0 || $probe->durationMs > $this->maxDurationMs) {
            throw new RuntimeException('Duration is outside the allowed range.');
        }
        if ($probe->sizeBytes <= 0 || $probe->sizeBytes > $this->maxSizeBytes) {
            throw new RuntimeException('File size is outside the allowed range.');
        }
        if ($probe->width !== null && $probe->width > $this->maxDimension) {
            throw new RuntimeException('Video width exceeds the limit.');
        }
        if ($probe->height !== null && $probe->height > $this->maxDimension) {
            throw new RuntimeException('Video height exceeds the limit.');
        }

        if ($intendedType === 'video' && $probe->videoStreams === []) {
            throw new RuntimeException('No video stream found in a video upload.');
        }
        if ($intendedType === 'audio' && $probe->audioStreams === []) {
            throw new RuntimeException('No audio stream found in an audio upload.');
        }
        if ($probe->audioStreams !== [] && $probe->audioCodec === null) {
            throw new RuntimeException('Audio codec could not be determined.');
        }
    }
}
