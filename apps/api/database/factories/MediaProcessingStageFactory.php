<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\ProcessingStage as StageEnum;
use App\Enums\ProcessingState;
use App\Models\Media;
use App\Models\MediaProcessingStage;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<MediaProcessingStage> */
class MediaProcessingStageFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'media_id' => Media::factory(),
            'stage' => StageEnum::Probe,
            'state' => ProcessingState::Queued,
            'attempt' => 1,
            'correlation_id' => fake()->uuid(),
            'worker_version' => 'v1',
        ];
    }
}
