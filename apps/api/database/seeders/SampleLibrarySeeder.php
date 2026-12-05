<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\PublicationStatus;
use App\Enums\TranscriptSourceType;
use App\Models\Artist;
use App\Models\Event;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\Playlist;
use App\Models\PlaylistItem;
use App\Models\SearchIndexOutbox;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use App\Models\User;
use Illuminate\Database\Seeder;

/** Development-only sample library: ministers, playlists, events, local audio + LRC. */
class SampleLibrarySeeder extends Seeder
{
    public function run(): void
    {
        $demo = User::query()->firstOrCreate(
            ['email' => 'dev@example.com'],
            ['name' => 'Dev', 'password' => bcrypt('password123'), 'is_active' => true],
        );
        $editor = User::query()->firstOrCreate(
            ['email' => 'editor@example.com'],
            ['name' => 'Editor', 'password' => bcrypt('password123'), 'is_active' => true],
        );

        // Ministers / artists.
        $ministers = [];
        foreach (['Theophilus Sunday', 'Miriam K.', 'Nathaniel Bassey', 'Eniola O'] as $name) {
            $ministers[$name] = Artist::query()->firstOrCreate(
                ['name' => $name],
                ['description' => "Worship minister — {$name}.", 'normalized_name' => strtolower($name)],
            );
        }

        // Events.
        foreach (['Sunrise Worship', 'Prayer & Worship Night', 'Bible Study'] as $index => $name) {
            Event::query()->firstOrCreate(
                ['name' => $name],
                [
                    'description' => "Join us for {$name}.",
                    'starts_at' => now()->addDays(3 + $index)->setTime(9 + $index, 0),
                ],
            );
        }

        // The user's local MP3 + LRC, seeded as a published media item when enabled.
        $this->seedLocalAudio($demo, $ministers['Theophilus Sunday']);

        // Playlists with ordered items.
        $mediaIds = Media::query()->published()->pluck('id');
        if ($mediaIds->isEmpty()) {
            return;
        }
        foreach ([
            ['Morning Worship', 'Start the day with worship.', 0],
            ['Prayer & Reflection', 'Slow moments with God.', 1],
            ['Recommended for You', 'A personalised mix.', 2],
        ] as [$title, $description, $offset]) {
            $playlist = Playlist::query()->firstOrCreate(
                ['user_id' => $demo->getKey(), 'title' => $title],
                ['description' => $description, 'visibility' => 'private'],
            );
            foreach ($mediaIds as $index => $mediaId) {
                PlaylistItem::query()->firstOrCreate(
                    ['playlist_id' => $playlist->getKey(), 'media_id' => $mediaId],
                    ['position' => $index + 1, 'added_by' => $demo->getKey()],
                );
            }
        }

        foreach ($mediaIds as $mediaId) {
            Like::query()->firstOrCreate(['user_id' => $demo->getKey(), 'media_id' => $mediaId]);
        }
        foreach ($ministers as $artist) {
            Follow::query()->firstOrCreate([
                'user_id' => $demo->getKey(),
                'followable_type' => 'artists',
                'followable_id' => $artist->getKey(),
            ]);
        }
    }

    private function seedLocalAudio(User $owner, Artist $artist): void
    {
        $path = (string) config('dev_media.path', '');
        $lrcPath = (string) config('dev_media.lrc_path', '');
        if (! config('dev_media.enabled', false) || $path === '' || $lrcPath === '' || ! is_file($path) || ! is_file($lrcPath)) {
            return;
        }

        $media = Media::query()->firstOrCreate(
            ['title' => 'My Desire'],
            [
                'owner_id' => $owner->getKey(),
                'media_type' => 'audio',
                'duration_ms' => 480_000,
                'primary_language' => 'en',
                'publication_status' => PublicationStatus::Published,
                'published_at' => now(),
            ],
        );
        $media->artists()->syncWithoutDetaching([$artist->getKey()]);

        $original = MediaAsset::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'asset_type' => 'original'],
            [
                'storage_disk' => 'local_dev',
                'object_key' => 'dev:my_desire.mp3',
                'mime_type' => 'audio/mpeg',
                'size_bytes' => filesize($path) ?: 0,
                'duration_ms' => 480_000,
                'status' => 'succeeded',
                'metadata' => ['dev_media' => true, 'filename' => basename($path)],
                'package_version' => 'v1',
            ],
        );
        MediaAsset::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'asset_type' => 'manifest'],
            [
                'storage_disk' => 'local_dev',
                'object_key' => 'dev:my_desire.m3u8',
                'mime_type' => 'application/vnd.apple.mpegurl',
                'duration_ms' => 480_000,
                'status' => 'succeeded',
                'source_asset_id' => $original->getKey(),
                'package_version' => 'v1',
                'metadata' => ['segments' => []],
            ],
        );
        MediaAsset::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'asset_type' => 'audio_rendition'],
            [
                'storage_disk' => 'local_dev',
                'object_key' => 'dev:my_desire.mp3',
                'mime_type' => 'audio/mpeg',
                'codec' => 'mp3',
                'bitrate' => 64_000,
                'duration_ms' => 480_000,
                'status' => 'succeeded',
                'source_asset_id' => $original->getKey(),
                'package_version' => 'v1',
            ],
        );

        $segments = $this->parseLrc((string) file_get_contents($lrcPath));
        $transcript = Transcript::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'version_number' => 1],
            [
                'language' => 'en',
                'source_type' => TranscriptSourceType::Imported,
                'model_name' => 'lrc',
                'model_version' => 'lrc-parser',
                'status' => 'draft',
                'is_current' => true,
                'configuration' => ['source' => basename($lrcPath)],
            ],
        );
        SearchIndexOutbox::query()->firstOrCreate([
            'event_type' => 'media.published',
            'aggregate_type' => 'media',
            'aggregate_id' => $media->getKey(),
        ], [
            'payload' => ['media_id' => $media->getKey()],
            'status' => 'pending',
            'available_at' => now(),
        ]);

        foreach ($segments as $index => $segment) {
            TranscriptSegment::query()->firstOrCreate(
                ['transcript_id' => $transcript->getKey(), 'sequence' => $index + 1],
                [
                    'media_id' => $media->getKey(),
                    'start_ms' => $segment['start_ms'],
                    'end_ms' => $segment['end_ms'],
                    'text' => $segment['text'],
                    'segment_type' => 'sung_lyric',
                    'confidence' => 1.0,
                ],
            );
        }
    }

    /** @return list<array{start_ms: int, end_ms: int, text: string}> */
    private function parseLrc(string $contents): array
    {
        $entries = [];
        foreach (preg_split('/\R/', $contents) ?: [] as $line) {
            if (! preg_match('/^\[(\d{1,3}):(\d{2})(?:\.(\d{1,3}))?\](.*)$/', trim($line), $matches)) {
                continue;
            }
            $minutes = (int) $matches[1];
            $seconds = (int) $matches[2];
            $fraction = $matches[3] ?? '0';
            $millis = (int) str_pad(substr($fraction, 0, 3), 3, '0');
            $start = ($minutes * 60 + $seconds) * 1000 + $millis;
            $text = trim($matches[4]);
            if ($text === '' || str_starts_with($text, '---')) {
                continue;
            }
            $entries[] = ['start_ms' => $start, 'text' => $text];
        }
        usort($entries, static fn (array $a, array $b): int => $a['start_ms'] <=> $b['start_ms']);

        $result = [];
        foreach ($entries as $index => $entry) {
            $end = $entries[$index + 1]['start_ms'] ?? ($entry['start_ms'] + 4000);
            if ($end <= $entry['start_ms']) {
                $end = $entry['start_ms'] + 4000;
            }
            $result[] = [
                'start_ms' => $entry['start_ms'],
                'end_ms' => min($end, $entry['start_ms'] + 30_000),
                'text' => $entry['text'],
            ];
        }

        return $result;
    }
}
