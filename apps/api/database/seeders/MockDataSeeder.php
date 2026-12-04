<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Domain\Search\Services\SearchIndexer;
use App\Enums\AssetType;
use App\Enums\PublicationStatus;
use App\Enums\TranscriptSourceType;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

/** Development-only mock data (never run in production). */
class MockDataSeeder extends Seeder
{
    public function run(): void
    {
        $owner = User::query()->firstOrCreate(
            ['email' => 'dev@example.com'],
            ['name' => 'Dev', 'password' => Hash::make('password123'), 'is_active' => true],
        );

        $media = Media::query()->updateOrCreate(
            ['title' => 'Sample Worship Song (mock)'],
            [
                'owner_id' => $owner->getKey(),
                'media_type' => 'audio',
                'duration_ms' => 3000,
                'primary_language' => 'en',
                'publication_status' => PublicationStatus::Published,
                'published_at' => now(),
            ],
        );

        MediaAsset::query()->updateOrCreate(
            ['media_id' => $media->getKey(), 'asset_type' => AssetType::AudioRendition, 'object_key' => 'mock/audio-64.wav'],
            [
                'storage_disk' => 'public', // mock only; real renditions are private + signed
                'mime_type' => 'audio/wav',
                'codec' => 'pcm_s16le',
                'bitrate' => 705_600,
                'status' => 'succeeded',
                'package_version' => 'v1',
            ],
        );

        $transcript = Transcript::query()->updateOrCreate(
            ['media_id' => $media->getKey(), 'version_number' => 1],
            [
                'language' => 'en',
                'source_type' => TranscriptSourceType::Machine,
                'model_name' => 'mock',
                'status' => 'draft',
                'is_current' => true,
            ],
        );

        TranscriptSegment::query()->updateOrCreate(
            ['transcript_id' => $transcript->getKey(), 'sequence' => 1],
            ['media_id' => $media->getKey(), 'start_ms' => 1500, 'end_ms' => 3000, 'text' => 'Sample worship tone', 'segment_type' => 'sung_lyric'],
        );

        // Populate the dev search projection so `/search` shows the mock data.
        $indexer = app(SearchIndexer::class);
        $indexer->indexMedia($media->fresh());
        $indexer->indexTranscript($transcript->fresh()->load('segments'));
    }
}
