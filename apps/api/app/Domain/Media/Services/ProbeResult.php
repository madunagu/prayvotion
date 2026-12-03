<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

/** Trusted technical metadata produced by ffprobe in an isolated worker. */
final class ProbeResult
{
    /** @param array<int, string> $audioStreams @param array<int, string> $videoStreams */
    public function __construct(
        public readonly string $format,
        public readonly int $durationMs,
        public readonly int $sizeBytes,
        public readonly array $audioStreams,
        public readonly array $videoStreams,
        public readonly int $streamCount,
        public readonly ?int $width = null,
        public readonly ?int $height = null,
        public readonly ?float $frameRate = null,
        public readonly ?int $rotation = null,
        public readonly ?string $audioCodec = null,
        public readonly ?int $sampleRate = null,
        public readonly array $tags = [],
    ) {}
}
