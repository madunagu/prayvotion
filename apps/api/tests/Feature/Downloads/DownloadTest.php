<?php

declare(strict_types=1);

namespace Tests\Feature\Downloads;

use App\Enums\AssetType;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DownloadTest extends TestCase
{
    use RefreshDatabase;

    private function publishedMediaWithAudio(): Media
    {
        $media = Media::factory()->published()->create();
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::AudioRendition,
            'object_key' => 'packages/v1/audio-64.mp4',
            'bitrate' => 64_000,
            'size_bytes' => 500_000,
            'checksum' => 'abc123',
            'status' => 'succeeded',
        ]);
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::AudioRendition,
            'object_key' => 'packages/v1/audio-192.mp4',
            'bitrate' => 192_000,
            'size_bytes' => 1_500_000,
            'status' => 'succeeded',
        ]);

        return $media;
    }

    public function test_authenticated_user_can_get_short_lived_download_descriptor(): void
    {
        config()->set('uploads.storage_adapter', 'fake');
        $media = $this->publishedMediaWithAudio();
        $user = User::factory()->create();

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/download?mode=audio")
            ->assertOk()
            ->assertJsonPath('data.mode', 'audio')
            ->assertJsonPath('data.checksum', 'abc123')
            ->assertJsonStructure(['data' => ['url', 'expires_in', 'rendition_id']]);
    }

    public function test_data_saver_prefers_lowest_bitrate_audio(): void
    {
        config()->set('uploads.storage_adapter', 'fake');
        $media = $this->publishedMediaWithAudio();
        $user = User::factory()->create();

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/download?data_saver=1")
            ->assertOk()
            ->assertJsonPath('data.rendition_id', 'packages/v1/audio-64.mp4');
    }

    public function test_download_requires_authentication(): void
    {
        $media = $this->publishedMediaWithAudio();

        $this->getJson("/api/v1/media/{$media->getKey()}/download")->assertUnauthorized();
    }

    public function test_pending_media_cannot_be_downloaded(): void
    {
        config()->set('uploads.storage_adapter', 'fake');
        $media = Media::factory()->create(['publication_status' => PublicationStatus::Draft]);
        $user = User::factory()->create();

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/download")
            ->assertStatus(422);
    }

    public function test_unavailable_rendition_is_rejected(): void
    {
        config()->set('uploads.storage_adapter', 'fake');
        $media = $this->publishedMediaWithAudio();
        $user = User::factory()->create();

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}/download?rendition_id=nope.mp4")
            ->assertStatus(422);
    }
}
