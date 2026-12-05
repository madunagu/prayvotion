<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\PublicationStatus;
use App\Models\Devotional;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Devotional> */
class DevotionalFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'author_id' => User::factory(),
            'title' => fake()->sentence(3),
            'summary' => fake()->sentence(),
            'body' => fake()->paragraph(),
            'publication_status' => PublicationStatus::Published,
            'published_at' => now(),
        ];
    }
}
