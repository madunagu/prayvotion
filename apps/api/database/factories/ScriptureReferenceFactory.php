<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\ScriptureReference;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<ScriptureReference> */
class ScriptureReferenceFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'book' => 'Psalm',
            'chapter' => fake()->numberBetween(1, 150),
            'verse_start' => fake()->numberBetween(1, 10),
            'translation' => 'KJV',
            'text' => fake()->sentence(),
        ];
    }
}
