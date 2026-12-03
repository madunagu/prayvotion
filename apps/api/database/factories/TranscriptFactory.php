<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\TranscriptSourceType;
use App\Enums\TranscriptStatus;
use App\Models\Media;
use App\Models\Transcript;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Transcript> */
class TranscriptFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'media_id' => Media::factory(),
            'language' => 'en',
            'source_type' => TranscriptSourceType::Machine,
            'model_name' => 'faster-whisper',
            'model_version' => 'small-v1',
            'status' => TranscriptStatus::Draft,
            'version_number' => 1,
            'is_current' => true,
        ];
    }
}
