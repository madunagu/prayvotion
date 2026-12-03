<?php

declare(strict_types=1);

namespace App\Domain\Search;

final class SearchResult
{
    /** @param array<string, mixed> $extra */
    public function __construct(
        public readonly string $type,
        public readonly string $id,
        public readonly string $title,
        public readonly ?string $excerpt,
        public readonly string $matchType,
        public readonly float $score,
        public readonly ?int $startMs = null,
        public readonly ?int $endMs = null,
        public readonly ?int $transcriptVersion = null,
        public readonly ?string $segmentId = null,
        public readonly ?string $language = null,
        public readonly array $extra = [],
    ) {}
}
