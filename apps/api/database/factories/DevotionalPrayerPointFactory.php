<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\Devotional;
use App\Models\DevotionalPrayerPoint;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<DevotionalPrayerPoint> */
class DevotionalPrayerPointFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'devotional_id' => Devotional::factory(),
            'sequence' => fake()->numberBetween(1, 20),
            'title' => fake()->sentence(3),
            'body' => fake()->sentence(),
        ];
    }
}
