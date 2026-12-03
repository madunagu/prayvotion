<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\AssetType;
use App\Models\Media;
use App\Models\MediaAsset;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<MediaAsset> */
class MediaAssetFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'media_id' => Media::factory(),
            'asset_type' => AssetType::Original,
            'storage_disk' => 'private',
            'object_key' => 'assets/'.fake()->uuid().'.mp4',
            'mime_type' => 'video/mp4',
            'size_bytes' => fake()->numberBetween(1000, 999999),
            'status' => 'succeeded',
            'package_version' => 'v1',
        ];
    }
}
