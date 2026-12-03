<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\UploadState;
use App\Models\UploadSession;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<UploadSession> */
class UploadSessionFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'owner_id' => User::factory(),
            'idempotency_key' => fake()->unique()->uuid(),
            'intended_media_type' => 'audio',
            'original_filename' => fake()->word().'.mp3',
            'declared_mime_type' => 'audio/mpeg',
            'declared_size' => fake()->numberBetween(1_000, 50_000_000),
            'storage_disk' => 'fake',
            'object_key' => 'uploads/'.fake()->uuid(),
            'part_size' => 8 * 1024 * 1024,
            'total_parts' => 1,
            'state' => UploadState::Created->value,
            'expires_at' => now()->addHour(),
        ];
    }
}
