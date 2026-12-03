<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\Media;
use App\Models\Playlist;
use App\Models\PlaylistItem;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<PlaylistItem> */
class PlaylistItemFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'playlist_id' => Playlist::factory(),
            'media_id' => Media::factory(),
            'position' => fake()->numberBetween(1, 1000),
        ];
    }
}
