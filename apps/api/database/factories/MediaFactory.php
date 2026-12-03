<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Media> */
class MediaFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'title' => fake()->sentence(3),
            'description' => fake()->optional()->sentence(),
            'media_type' => fake()->randomElement(['audio', 'video']),
            'duration_ms' => fake()->numberBetween(30_000, 600_000),
            'primary_language' => 'en',
            'publication_status' => PublicationStatus::Draft->value,
            'owner_id' => User::factory(),
        ];
    }

    public function published(): static
    {
        return $this->state(fn (array $attributes): array => [
            'publication_status' => PublicationStatus::Published->value,
            'published_at' => now(),
        ]);
    }
}
