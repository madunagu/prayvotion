<?php

declare(strict_types=1);

namespace App\Domain\Catalogue\Services;

use App\Domain\Catalogue\CatalogueTypes;
use App\Models\EntityAlias;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Collection;

/**
 * Read-only duplicate suggestions. Never merges or creates records — the uploader
 * or administrator confirms a match explicitly (plan §7.2, Phase 3 acceptance).
 */
final class DuplicateMatcher
{
    public function __construct(private readonly NameNormalizer $normalizer) {}

    /**
     * @param  class-string<Model>  $modelClass
     * @return Collection<int, array{entity: Model, score: float, reason: string}>
     */
    public function candidates(string $modelClass, string $name, int $limit = 5): Collection
    {
        $normalized = $this->normalizer->normalize($name);
        if ($normalized === '') {
            return collect();
        }

        $found = collect();

        $exact = $modelClass::query()->where('normalized_name', $normalized)->limit($limit)->get();
        foreach ($exact as $entity) {
            $found->put($entity->getKey(), ['entity' => $entity, 'score' => 1.0, 'reason' => 'exact_name']);
        }

        $aliasHits = EntityAlias::query()
            ->where('normalized_alias', $normalized)
            ->whereIn('aliasable_type', $this->typesFor($modelClass))
            ->with('aliasable')
            ->limit($limit * 2)
            ->get();
        foreach ($aliasHits as $alias) {
            $entity = $alias->aliasable;
            if ($entity instanceof Model && ! $found->has($entity->getKey())) {
                $found->put($entity->getKey(), ['entity' => $entity, 'score' => 0.95, 'reason' => 'alias']);
            }
        }

        // Bounded prefilter; a production deployment can replace this with trigram
        // similarity in PostgreSQL. Suggestions are advisory only.
        $prefix = mb_substr($normalized, 0, 4);
        $nearby = $modelClass::query()
            ->where('normalized_name', 'like', $prefix.'%')
            ->limit(50)
            ->get();
        foreach ($nearby as $entity) {
            if ($found->has($entity->getKey())) {
                continue;
            }
            $similarity = $this->similarity($normalized, (string) $entity->getAttribute('normalized_name'));
            if ($similarity >= 0.75) {
                $found->put($entity->getKey(), [
                    'entity' => $entity,
                    'score' => round($similarity, 3),
                    'reason' => 'similar_name',
                ]);
            }
        }

        return $found
            ->sortByDesc('score')
            ->take($limit)
            ->values();
    }

    /**
     * Resolve the aliasable_type values that belong to a model class.
     *
     * @param  class-string<Model>  $modelClass
     * @return list<string>
     */
    private function typesFor(string $modelClass): array
    {
        return array_keys(array_filter(
            CatalogueTypes::MAP,
            static fn (string $class): bool => $class === $modelClass,
        ));
    }

    private function similarity(string $a, string $b): float
    {
        $max = max(mb_strlen($a), mb_strlen($b));
        if ($max === 0) {
            return 1.0;
        }

        return 1 - (levenshtein($a, $b) / $max);
    }
}
