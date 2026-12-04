<?php

declare(strict_types=1);

namespace App\Domain\Search\Adapters;

use App\Domain\Search\Contracts\SearchIndex;
use App\Domain\Search\SearchHit;

/**
 * In-memory search projection for tests/dev. Implements conservative lexical
 * retrieval (exact, alias, prefix, bounded typo) with stable IDs and deterministic
 * ordering. Optionally persists to a JSON file so separate HTTP requests see the
 * same index (development only — production binds a Meilisearch adapter).
 */
final class FakeSearchIndex implements SearchIndex
{
    /** @var array<string, array<string, array<string, mixed>>> */
    private array $indexes = [];

    /** @var array<string, string> */
    private array $aliases = [];

    public function __construct(
        private readonly bool $persist = false,
        private readonly ?string $path = null,
    ) {
        $this->load();
    }

    private function filePath(): string
    {
        return $this->path ?? storage_path('app/search/fake-index.json');
    }

    private function load(): void
    {
        if (! $this->persist) {
            return;
        }
        $path = $this->filePath();
        if (! is_file($path)) {
            return;
        }
        $data = json_decode((string) file_get_contents($path), true);
        if (is_array($data)) {
            $this->indexes = $data['indexes'] ?? [];
            $this->aliases = $data['aliases'] ?? [];
        }
    }

    private function save(): void
    {
        if (! $this->persist) {
            return;
        }
        $path = $this->filePath();
        if (! is_dir(dirname($path))) {
            mkdir(dirname($path), 0755, true);
        }
        file_put_contents($path, json_encode([
            'indexes' => $this->indexes,
            'aliases' => $this->aliases,
        ]));
    }

    public function createIndex(string $name): void
    {
        $this->indexes[$name] ??= [];
        $this->save();
    }

    public function upsert(string $index, array $documents): void
    {
        $this->createIndex($index);
        foreach ($documents as $document) {
            $id = (string) $document['id'];
            $this->indexes[$index][$id] = $document;
        }
        $this->save();
    }

    public function delete(string $index, array $ids): void
    {
        foreach ($ids as $id) {
            unset($this->indexes[$index][$id]);
        }
        $this->save();
    }

    public function clear(string $index): void
    {
        $this->indexes[$index] = [];
        $this->save();
    }

    public function search(string $index, string $query, array $filters, int $limit): array
    {
        $index = $this->resolve($index);
        $documents = $this->indexes[$index] ?? [];
        $needle = mb_strtolower(trim($query));

        if ($needle === '') {
            return [];
        }

        $hits = [];
        foreach ($documents as $id => $document) {
            if (! $this->matchesFilters($document, $filters)) {
                continue;
            }

            [$score, $type] = $this->score($document, $needle);
            if ($score > 0) {
                $hits[] = new SearchHit($id, $score, $type, $document);
            }
        }

        usort($hits, static fn (SearchHit $a, SearchHit $b): int => [$b->score, $a->id] <=> [$a->score, $b->id]);

        return array_slice($hits, 0, $limit);
    }

    public function swap(string $alias, string $index): void
    {
        $this->createIndex($index);
        $this->aliases[$alias] = $index;
        $this->save();
    }

    public function documentCount(string $index): int
    {
        return count($this->indexes[$this->resolve($index)] ?? []);
    }

    public function resolve(string $alias): string
    {
        return $this->aliases[$alias] ?? $alias;
    }

    /** @return array{0: float, 1: string} */
    private function score(array $document, string $needle): array
    {
        $fields = array_filter([
            $document['title'] ?? null,
            $document['name'] ?? null,
            $document['text'] ?? null,
            is_array($document['artist_names'] ?? null) ? implode(' ', $document['artist_names']) : null,
            is_array($document['minister_names'] ?? null) ? implode(' ', $document['minister_names']) : null,
            is_array($document['search_aliases'] ?? null) ? implode(' ', $document['search_aliases']) : null,
        ]);

        $best = 0.0;
        $type = 'none';
        foreach ($fields as $field) {
            $field = mb_strtolower((string) $field);

            if ($field === $needle) {
                return [1.0, 'exact'];
            }
            if (in_array($needle, array_map('trim', explode(' ', $field)), true)) {
                $best = max($best, 0.95);
                $type = 'exact';
            }
            foreach (explode(' ', $field) as $token) {
                if ($token === '') {
                    continue;
                }
                if (str_starts_with($token, $needle)) {
                    if ($best < 0.8) {
                        $best = 0.8;
                        $type = 'prefix';
                    }
                } elseif (mb_strlen($needle) >= 4 && mb_strlen($token) >= 4
                    && levenshtein($needle, $token) <= 1) {
                    if ($best < 0.5) {
                        $best = 0.5;
                        $type = 'typo';
                    }
                }
            }
        }

        return [$best, $type];
    }

    private function matchesFilters(array $document, array $filters): bool
    {
        foreach ($filters as $field => $value) {
            if (! array_key_exists($field, $document)) {
                return false;
            }
            $actual = $document[$field];
            if (is_array($actual)) {
                if (! in_array($value, $actual, true)) {
                    return false;
                }
            } elseif ($actual !== $value) {
                return false;
            }
        }

        return true;
    }
}
