<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\PostImage;
use App\Models\WrittenPost;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<PostImage> */
class PostImageFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'post_id' => WrittenPost::factory(),
            'sequence' => fake()->numberBetween(1, 20),
            'image_url' => 'https://images.invalid/'.fake()->uuid().'.webp',
            'alt_text' => fake()->sentence(3),
        ];
    }
}
