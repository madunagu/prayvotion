<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Domain\DevMedia\Services\LocalDevMediaCatalog;
use App\Enums\PublicationStatus;
use App\Enums\TranscriptSourceType;
use App\Models\Artist;
use App\Models\Event;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\Organisation;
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

        $ministers = [];
        foreach (['Theophilus Sunday', 'Miriam K.', 'Nathaniel Bassey', 'Eniola O'] as $name) {
            $ministers[$name] = Artist::query()->firstOrCreate(
                ['name' => $name],
                ['description' => "Worship minister — {$name}.", 'normalized_name' => strtolower($name)],
            );
        }

        // Church team hierarchy (ordered, labelled roles) for the demo church.
        $church = Organisation::query()->firstOrCreate(
            ['name' => 'Grace Assembly Church'],
            ['description' => 'Demo church team.', 'normalized_name' => 'grace assembly church'],
        );
        $teamRoles = [
            'Theophilus Sunday' => ['role' => 'worship_leader', 'role_label' => 'Worship Leader'],
            'Miriam K.' => ['role' => 'vocalist', 'role_label' => 'Vocalist'],
            'Nathaniel Bassey' => ['role' => 'minister', 'role_label' => 'Guest Minister'],
            'Eniola O' => ['role' => 'vocalist', 'role_label' => 'Vocalist'],
        ];
        $teamSync = [];
        $order = 0;
        foreach ($teamRoles as $name => $role) {
            $teamSync[$ministers[$name]->getKey()] = [...$role, 'display_order' => $order++];
        }
        $church->artists()->sync($teamSync);

        foreach (['Sunrise Worship', 'Prayer & Worship Night', 'Bible Study', 'Sunday Worship Gathering'] as $index => $name) {
            // updateOrCreate keeps demo events upcoming when the seeder is re-run.
            Event::query()->updateOrCreate(
                ['name' => $name],
                [
                    'description' => "Join us for {$name}.",
                    'starts_at' => now()->addDays(3 + $index)->setTime(9 + $index, 0),
                ],
            );
        }

        // Featured hierarchy for demo events (ordered, labelled roles).
        $featuredRoles = [
            ['Theophilus Sunday', 'lead_worshipper', 'Lead Worshipper'],
            ['Miriam K.', 'vocalist', 'Vocalist'],
        ];
        foreach (Event::query()->get() as $demoEvent) {
            $featured = [];
            foreach ($featuredRoles as $i => [$name, $role, $label]) {
                $featured[$ministers[$name]->getKey()] = [
                    'role' => $role,
                    'role_label' => $label,
                    'display_order' => $i,
                ];
            }
            $demoEvent->artists()->syncWithoutDetaching($featured);
            $demoEvent->organisations()->syncWithoutDetaching([$church->getKey() => ['role' => 'host', 'display_order' => 0]]);
        }

        $catalog = new LocalDevMediaCatalog((string) config('dev_media.token', ''));
        foreach ($catalog->tracks() as $track) {
            $this->seedTrack($demo, $ministers['Theophilus Sunday'], $track);
        }

        $mediaIds = Media::query()->published()->pluck('id');
        foreach ([
            ['Morning Worship', 'Start the day with worship.'],
            ['Prayer & Reflection', 'Slow moments with God.'],
            ['Recommended for You', 'A personalised mix.'],
        ] as [$title, $description]) {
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

    /** @param array{path: string, name: string, stem: string, lrc_path: ?string, token: string} $track */
    private function seedTrack(User $owner, Artist $defaultArtist, array $track): void
    {
        if (! config('dev_media.enabled', false)) {
            return;
        }

        $tags = [];
        $segments = [];
        if ($track['lrc_path'] !== null && is_file($track['lrc_path'])) {
            [$tags, $segments] = $this->parseLrc((string) file_get_contents($track['lrc_path']));
        }

        $title = ucwords(str_replace(['_', '-'], ' ', $tags['ti'] ?? $track['name']));
        $artistName = $tags['ar'] ?? $defaultArtist->name;
        $artist = Artist::query()->firstOrCreate(
            ['name' => $artistName],
            ['description' => "Worship minister — {$artistName}.", 'normalized_name' => strtolower($artistName)],
        );

        $media = Media::query()->firstOrCreate(
            ['title' => $title],
            [
                'owner_id' => $owner->getKey(),
                'description' => isset($tags['al']) ? "Album: {$tags['al']}" : null,
                'media_type' => 'audio',
                'duration_ms' => 480_000,
                'primary_language' => strtolower($tags['la'] ?? 'en'),
                'publication_status' => PublicationStatus::Published,
                'published_at' => now(),
            ],
        );
        $media->artists()->sync([
            $artist->getKey() => [
                'contribution_role' => 'lead_vocalist',
                'role_label' => 'Lead Vocalist',
                'display_order' => 0,
            ],
            $defaultArtist->getKey() => [
                'contribution_role' => 'minister',
                'role_label' => 'Minister',
                'display_order' => 1,
            ],
        ]);

        $objectKey = 'dev:'.$track['stem'];
        $size = filesize($track['path']) ?: 0;
        $metadata = [
            'dev_media' => true,
            'dev_media_token' => $track['token'],
            'filename' => basename($track['path']),
        ];

        $original = MediaAsset::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'asset_type' => 'original'],
            [
                'storage_disk' => 'local_dev',
                'object_key' => $objectKey,
                'mime_type' => 'audio/mpeg',
                'size_bytes' => $size,
                'duration_ms' => 480_000,
                'status' => 'succeeded',
                'metadata' => $metadata,
                'package_version' => 'v1',
            ],
        );
        MediaAsset::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'asset_type' => 'manifest'],
            [
                'storage_disk' => 'local_dev',
                'object_key' => $objectKey.'.m3u8',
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
                'object_key' => $objectKey,
                'mime_type' => 'audio/mpeg',
                'codec' => 'mp3',
                'bitrate' => 64_000,
                'duration_ms' => 480_000,
                'status' => 'succeeded',
                'source_asset_id' => $original->getKey(),
                'package_version' => 'v1',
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

        if ($segments === []) {
            return;
        }
        $transcript = Transcript::query()->firstOrCreate(
            ['media_id' => $media->getKey(), 'version_number' => 1],
            [
                'language' => strtolower($tags['la'] ?? 'en'),
                'source_type' => TranscriptSourceType::Imported,
                'model_name' => 'lrc',
                'model_version' => 'lrc-parser',
                'status' => 'draft',
                'is_current' => true,
                'configuration' => ['source' => basename($track['lrc_path'] ?? '')],
            ],
        );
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

    /** @return array{0: array<string, string>, 1: list<array{start_ms: int, end_ms: int, text: string}>} */
    private function parseLrc(string $contents): array
    {
        $tags = [];
        $entries = [];
        foreach (preg_split('/\R/', $contents) ?: [] as $line) {
            $line = trim($line);
            if (preg_match('/^\[([a-z]{2}):([^\]]*)\]$/i', $line, $tag)) {
                $tags[strtolower($tag[1])] = trim($tag[2]);

                continue;
            }
            if (! preg_match('/^\[(\d{1,3}):(\d{2})(?:\.(\d{1,3}))?\](.*)$/', $line, $matches)) {
                continue;
            }
            $millis = (int) str_pad(substr($matches[3] ?? '0', 0, 3), 3, '0');
            $start = ((int) $matches[1] * 60 + (int) $matches[2]) * 1000 + $millis;
            $text = trim($matches[4]);
            if ($text === '' || str_starts_with($text, '---')) {
                continue;
            }
            $entries[] = ['start_ms' => $start, 'text' => $text];
        }
        usort($entries, static fn (array $a, array $b): int => $a['start_ms'] <=> $b['start_ms']);

        $segments = [];
        foreach ($entries as $index => $entry) {
            $end = $entries[$index + 1]['start_ms'] ?? ($entry['start_ms'] + 4000);
            if ($end <= $entry['start_ms']) {
                $end = $entry['start_ms'] + 4000;
            }
            $segments[] = [
                'start_ms' => $entry['start_ms'],
                'end_ms' => min($end, $entry['start_ms'] + 30_000),
                'text' => $entry['text'],
            ];
        }

        return [$tags, $segments];
    }
}
