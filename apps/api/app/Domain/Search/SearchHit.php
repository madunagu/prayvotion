<?php

declare(strict_types=1);

namespace App\Domain\Search;

final class SearchHit
{
    /** @param array<string, mixed> $document */
    public function __construct(
        public readonly string $id,
        public readonly float $score,
        public readonly string $matchType,
        public readonly array $document,
    ) {}
}
