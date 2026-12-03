<?php

declare(strict_types=1);

namespace App\Domain\Search\Services;

use App\Models\SearchAlias;
use Normalizer;

/** Conservative normalisation + reviewed alias/phonetic variants (plan §10.3). */
final class SearchQueryNormalizer
{
    public function __construct(private readonly PhoneticEncoder $phonetic) {}

    public function normalize(string $query): string
    {
        $value = Normalizer::normalize(trim($query), Normalizer::FORM_C) ?: $query;
        $value = mb_strtolower($value, 'UTF-8');

        return (string) preg_replace('/\s+/u', ' ', $value);
    }

    /**
     * Returns the original query FIRST (never replaced by a guess), then reviewed
     * aliases and a bounded phonetic variant for English. No n-grams or transliteration.
     *
     * @return list<string>
     */
    public function variants(string $query, string $language = 'en'): array
    {
        $normalized = $this->normalize($query);
        if ($normalized === '') {
            return [];
        }

        $variants = [$normalized];
        $words = explode(' ', $normalized);

        $aliases = SearchAlias::query()
            ->where('review_status', 'approved')
            ->whereIn('variant', $words)
            ->where('language', $language)
            ->get(['variant', 'canonical_term']);

        foreach ($aliases as $alias) {
            $replaced = str_replace($alias->variant, $alias->canonical_term, $normalized);
            if (! in_array($replaced, $variants, true)) {
                $variants[] = $replaced;
            }
        }

        if (config('search.phonetic_enabled', true) && $language === 'en') {
            $encoded = implode(' ', array_map(
                fn (string $word): string => mb_strlen($word) >= (int) config('search.phonetic_min_length', 5)
                    ? $this->phonetic->encode($word)
                    : $word,
                $words,
            ));
            if ($encoded !== $normalized && ! in_array($encoded, $variants, true)) {
                $variants[] = $encoded;
            }
        }

        return $variants;
    }
}
