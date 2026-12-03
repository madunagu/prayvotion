<?php

declare(strict_types=1);

namespace App\Domain\Transcription;

/** A segment in chunk-relative time (as produced by the speech model). */
final class RawSegment
{
    public function __construct(
        public readonly int $startMs,
        public readonly int $endMs,
        public readonly string $text,
        public readonly ?float $confidence = null,
        public readonly string $segmentType = 'unknown',
    ) {}
}

final class TranscriptionResult
{
    /** @param list<RawSegment> $segments */
    public function __construct(
        public readonly string $language,
        public readonly array $segments,
        public readonly ?float $languageConfidence = null,
    ) {}
}
