<?php

declare(strict_types=1);

namespace Tests\Unit\Catalogue;

use App\Domain\Catalogue\Services\NameNormalizer;
use Tests\TestCase;

class NameNormalizerTest extends TestCase
{
    public function test_normalizes_case_punctuation_and_whitespace(): void
    {
        $normalizer = new NameNormalizer;

        $this->assertSame('the lord is my shepherd', $normalizer->normalize('  The Lord-is  my  Shepherd!  '));
        $this->assertSame('', $normalizer->normalize(null));
    }

    public function test_preserves_meaningful_diacritics(): void
    {
        $normalizer = new NameNormalizer;

        $this->assertSame('réunion', $normalizer->normalize('RÉUNION'));
        $this->assertSame('réunion', $normalizer->normalize("re\u{0301}union"));
    }
}
