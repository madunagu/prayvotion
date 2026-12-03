<?php

declare(strict_types=1);

namespace App\Domain\Search\Contracts;

/** Boundary around Meilisearch. Domain code never calls the vendor SDK directly. */
interface SearchIndex
{
    /** @param list<array<string, mixed>> $documents */
    public function upsert(string $index, array $documents): void;

    /** @param list<string> $ids */
    public function delete(string $index, array $ids): void;

    public function clear(string $index): void;

    /** @param array<string, mixed> $filters */
    public function search(string $index, string $query, array $filters, int $limit): array;

    public function createIndex(string $name): void;

    /** Atomically point an alias at a new index (rebuild/swap). */
    public function swap(string $alias, string $index): void;

    public function documentCount(string $index): int;

    public function resolve(string $alias): string;
}
