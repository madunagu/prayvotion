<?php

declare(strict_types=1);

namespace Tests\Unit\Search;

use App\Domain\Search\Services\PhoneticEncoder;
use App\Domain\Search\Services\SearchQueryNormalizer;
use Database\Seeders\SearchAliasSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class QueryNormalizerTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(SearchAliasSeeder::class);
    }

    public function test_normalization_preserves_diacritics_and_casts_case(): void
    {
        $normalizer = new SearchQueryNormalizer(new PhoneticEncoder);

        $this->assertSame('réunion service', $normalizer->normalize('  Réunion   SERVICE '));
    }

    public function test_original_query_is_always_first_and_alias_is_added(): void
    {
        $normalizer = new SearchQueryNormalizer(new PhoneticEncoder);
        $variants = $normalizer->variants('sheperd');

        $this->assertSame('sheperd', $variants[0]);
        $this->assertContains('shepherd', $variants);
    }

    public function test_phonetic_variant_only_for_longer_english_words(): void
    {
        $normalizer = new SearchQueryNormalizer(new PhoneticEncoder);

        $short = $normalizer->variants('cat');
        $this->assertCount(1, $short, 'Short words must not get phonetic broadening');

        $long = $normalizer->variants('resurrection');
        $this->assertGreaterThan(1, count($long));
        $this->assertSame('resurrection', $long[0]);
    }
}
