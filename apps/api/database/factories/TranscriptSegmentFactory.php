<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\SegmentType;
use App\Models\Media;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<TranscriptSegment> */
class TranscriptSegmentFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'transcript_id' => Transcript::factory(),
            'media_id' => Media::factory(),
            'sequence' => fake()->unique()->numberBetween(1, 100000),
            'start_ms' => fake()->numberBetween(0, 100000),
            'end_ms' => fake()->numberBetween(100001, 200000),
            'text' => fake()->sentence(),
            'segment_type' => SegmentType::Speech,
        ];
    }
}
