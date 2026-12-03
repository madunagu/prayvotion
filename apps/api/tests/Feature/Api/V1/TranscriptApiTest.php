<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\Services\TranscriptVersioner;
use App\Enums\Role;
use App\Models\Media;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class TranscriptApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_transcript_returns_only_bounded_segments_and_labels_machine_output(): void
    {
        $user = User::factory()->create();
        $user->assignRole(Role::Admin->value);
        $media = Media::factory()->published()->create();
        $versioner = new TranscriptVersioner;
        $transcript = $versioner->createMachineVersion($media->getKey(), 'en', 'faster-whisper', 'small', []);
        $versioner->storeSegments($transcript, [
            new RawSegment(1_000, 2_000, 'early'),
            new RawSegment(120_000, 121_000, 'late'),
        ], 180_000);

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/transcript?from_ms=0&to_ms=10000")
            ->assertOk()
            ->assertJsonPath('data.version_number', 1)
            ->assertJsonPath('data.is_machine_generated', true)
            ->assertJsonCount(1, 'data.segments')
            ->assertJsonPath('data.segments.0.text', 'early');

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/transcript?from_ms=110000&to_ms=130000")
            ->assertOk()
            ->assertJsonCount(1, 'data.segments')
            ->assertJsonPath('data.segments.0.text', 'late');
    }

    public function test_transcript_limit_is_enforced(): void
    {
        $user = User::factory()->create();
        $user->assignRole(Role::Admin->value);
        $media = Media::factory()->published()->create();
        $versioner = new TranscriptVersioner;
        $transcript = $versioner->createMachineVersion($media->getKey(), 'en', 'm', '1', []);
        $versioner->storeSegments($transcript, [
            new RawSegment(1_000, 2_000, 'one'),
            new RawSegment(2_000, 3_000, 'two'),
        ], 10_000);

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/transcript?from_ms=0&to_ms=5000&limit=1")
            ->assertOk()
            ->assertJsonCount(1, 'data.segments');
    }
}
