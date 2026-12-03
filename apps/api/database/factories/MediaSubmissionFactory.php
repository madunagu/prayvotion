<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\EditorialState;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<MediaSubmission> */
class MediaSubmissionFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'media_id' => Media::factory(),
            'owner_id' => User::factory(),
            'editorial_status' => EditorialState::Draft,
            'version_number' => 1,
            'metadata_snapshot' => [
                'extracted' => ['title' => 'Extracted title'],
                'machine_suggestions' => ['artist' => 'Suggested Artist'],
                'user_confirmed' => [],
            ],
            'rights_confirmed' => false,
        ];
    }
}
