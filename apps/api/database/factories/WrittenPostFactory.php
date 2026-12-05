<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\PublicationStatus;
use App\Models\User;
use App\Models\WrittenPost;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<WrittenPost> */
class WrittenPostFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'author_id' => User::factory(),
            'title' => fake()->sentence(4),
            'body' => fake()->paragraphs(3, true),
            'excerpt' => fake()->optional()->sentence(),
            'publication_status' => PublicationStatus::Published,
            'published_at' => now(),
        ];
    }
}
