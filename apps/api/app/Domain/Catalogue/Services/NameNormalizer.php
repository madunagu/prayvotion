<?php

declare(strict_types=1);

namespace App\Domain\Catalogue\Services;

use Normalizer;

/**
 * Conservative search normalisation for catalogue names (plan §10.3).
 * Canonical composition preserves meaningful accents/diacritics; punctuation is
 * treated as whitespace. No transliteration or aggressive folding is performed.
 */
final class NameNormalizer
{
    public function normalize(?string $value): string
    {
        if ($value === null || $value === '') {
            return '';
        }

        $value = Normalizer::normalize($value, Normalizer::FORM_C) ?: $value;
        $value = mb_strtolower($value, 'UTF-8');
        $value = (string) preg_replace('/[\p{P}\p{S}]+/u', ' ', $value);
        $value = (string) preg_replace('/\s+/u', ' ', $value);

        return trim($value);
    }
}
