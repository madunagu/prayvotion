<?php

declare(strict_types=1);

namespace App\Domain\Search\Services;

/**
 * Conservative English phonetic key (a simplified Metaphone), scoped by caller to
 * longer tokens. A recall aid only — never replaces the literal query (plan §10.3).
 */
final class PhoneticEncoder
{
    public function encode(string $word): string
    {
        $word = mb_strtoupper(preg_replace('/[^a-z]/i', '', $word) ?? '');
        if ($word === '') {
            return '';
        }

        // Collapse common consonant classes and drop silent letters.
        $word = preg_replace(['/SCH/', '/PH/', '/GH/', '/(?:CK|K)/', '/(?:CE|CI|CY|SE|SI|SY)/'],
            ['S', 'F', '', 'K', 'S'], $word) ?? $word;
        $word = preg_replace('/([BDFGKLPrtVW])\1+/', '$1', $word) ?? $word;
        $word = preg_replace('/[^A-Z]/', '', $word) ?? $word;

        return mb_substr($word, 0, 6);
    }
}
