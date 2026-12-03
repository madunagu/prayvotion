<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Enums\AssetType;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PlaybackDescriptorTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config()->set('uploads.storage_adapter', 'fake');
        $this->seed(RolePermissionSeeder::class);
    }

    /** @param list<string> $segments */
    private function addPackage(Media $media, string $version, array $segments): void
    {
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::Manifest,
            'object_key' => "packages/{$version}/{$media->getKey()}/master.m3u8",
            'mime_type' => 'application/vnd.apple.mpegurl',
            'duration_ms' => 60_000,
            'package_version' => $version,
            'metadata' => ['segments' => $segments],
        ]);
    }

    public function test_descriptor_signs_manifest_and_every_child_and_lists_only_available_renditions(): void
    {
        $media = Media::factory()->published()->create(['duration_ms' => 60_000]);
        $this->addPackage($media, 'v1', ['packages/v1/a0.ts', 'packages/v1/v0.ts']);
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::AudioRendition,
            'object_key' => 'packages/v1/audio-96.mp4',
            'codec' => 'aac',
            'bitrate' => 96_000,
            'status' => 'succeeded',
            'package_version' => 'v1',
        ]);

        $response = $this->getJson("/api/v1/media/{$media->getKey()}/playback")->assertOk();

        $response->assertJsonPath('data.package_version', 'v1')
            ->assertJsonPath('data.duration_ms', 60_000)
            ->assertJsonPath('data.available_modes.0', 'audio')
            ->assertJsonCount(1, 'data.audio_renditions')
            ->assertJsonCount(0, 'data.video_renditions')
            ->assertJsonPath('data.transcript.available', false)
            ->assertJsonStructure(['data' => ['manifest' => ['url', 'expires_in', 'protected_children']]]);

        $manifest = $response->json('data.manifest');
        $this->assertStringContainsString('expires=', $manifest['url']);
        $this->assertCount(2, $manifest['protected_children']);
        foreach ($manifest['protected_children'] as $child) {
            $this->assertStringContainsString('expires=', $child['url']);
        }
        $this->assertLessThanOrEqual(600, $manifest['expires_in']);
    }

    public function test_pending_media_has_no_playback_descriptor(): void
    {
        $media = Media::factory()->create(['publication_status' => PublicationStatus::Draft]);
        $this->addPackage($media, 'v1', ['a.ts']);

        $this->getJson("/api/v1/media/{$media->getKey()}/playback")->assertStatus(409);

        $owner = User::factory()->create();
        $media->update(['owner_id' => $owner->getKey()]);
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::AudioRendition,
            'object_key' => 'packages/v1/audio-64.mp4',
            'status' => 'succeeded',
        ]);
        // Owner preview is still private and can receive a descriptor for review.
        $this->actingAs($owner)->getJson("/api/v1/media/{$media->getKey()}/playback")->assertOk();
    }

    public function test_unpublished_media_without_package_returns_unavailable(): void
    {
        $media = Media::factory()->published()->create();

        $this->getJson("/api/v1/media/{$media->getKey()}/playback")
            ->assertStatus(409)
            ->assertJsonPath('message', 'No playable package is available yet.');
    }

    public function test_manifest_with_no_renditions_is_unavailable(): void
    {
        $media = Media::factory()->published()->create();
        $this->addPackage($media, 'v1', ['a.ts']);

        $this->getJson("/api/v1/media/{$media->getKey()}/playback")
            ->assertStatus(409)
            ->assertJsonPath('message', 'No playable rendition is available.');
    }

    public function test_media_stores_no_permanent_playback_url(): void
    {
        $media = Media::factory()->published()->create();
        $this->addPackage($media, 'v1', ['a.ts']);
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::AudioRendition,
            'object_key' => 'packages/v1/audio-64.mp4',
            'status' => 'succeeded',
        ]);

        $response = $this->getJson("/api/v1/media/{$media->getKey()}/playback")->assertOk();
        $this->assertArrayNotHasKey('playback_url', $response->json('data'));
        $this->assertArrayNotHasKey('url', $response->json('data'));
        $this->assertStringNotContainsString('local/originals', json_encode($response->json('data')));
    }
}
