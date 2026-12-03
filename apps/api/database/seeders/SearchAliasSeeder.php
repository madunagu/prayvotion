<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Models\SearchAlias;
use Illuminate\Database\Seeder;

class SearchAliasSeeder extends Seeder
{
    public function run(): void
    {
        // Curated vocabulary: biblical names, worship terms, common ASR confusions.
        // Reviewed aliases only — never silently rewrite transcript text.
        $aliases = [
            ['shepherd', 'shepard', 'biblical'],
            ['shepherd', 'sheperd', 'asr_confusion'],
            ['hallelujah', 'halleluya', 'worship'],
            ['hallelujah', 'alleluia', 'worship'],
            ['resurrection', 'resurection', 'asr_confusion'],
            ['worship', 'worshp', 'asr_confusion'],
            ['jesus', 'yesus', 'asr_confusion'],
            ['holy spirit', 'holyspirit', 'worship'],
        ];

        foreach ($aliases as [$canonical, $variant, $category]) {
            SearchAlias::query()->firstOrCreate(
                ['variant' => $variant, 'language' => 'en'],
                [
                    'canonical_term' => $canonical,
                    'category' => $category,
                    'provenance' => 'curated',
                    'review_status' => 'approved',
                ],
            );
        }
    }
}
