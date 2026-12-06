<?php

declare(strict_types=1);

namespace App\Domain\Playback\Services;

use App\Domain\Playback\Exceptions\PlaybackPackageUnavailable;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\AssetType;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\Transcript;
use Illuminate\Support\Collection;

/**
 * Control-plane playback authorisation. Resolves only a validated, published package
 * and issues short-lived signed URLs for the manifest AND every child resource.
 * No permanent playback URL is stored on `media`, and bytes never flow through PHP.
 */
final class PlaybackDescriptorService
{
    public function __construct(private readonly StorageAdapter $storage) {}

    /** @return array<string, mixed> */
    public function describe(Media $media, bool $isPrivileged): array
    {
        if (! $isPrivileged && $media->publication_status !== PublicationStatus::Published) {
            throw new PlaybackPackageUnavailable('This media is not available for playback.');
        }

        $manifests = $media->mediaAssets()
            ->where('asset_type', AssetType::Manifest)
            ->where('status', 'succeeded')
            ->get()
            ->groupBy('package_version');

        if ($manifests->isEmpty()) {
            throw new PlaybackPackageUnavailable('No playable package is available yet.');
        }

        $packageVersion = (string) $manifests->keys()->sortDesc()->first();
        /** @var Collection<int, MediaAsset> $package */
        $package = $manifests->get($packageVersion);

        $master = $package->firstWhere('mime_type', 'application/vnd.apple.mpegurl')
            ?? $package->first();
        if ($master === null) {
            throw new PlaybackPackageUnavailable('Master manifest is missing.');
        }

        $ttl = (int) config('uploads.presigned_url_ttl_seconds');
        $masterUrl = $this->storage->presignDownload($master->object_key, $ttl);

        // Dev-only sample: stream a user-provided local MP3 through the tokenised
        // endpoint instead of object storage. Never enabled in production.
        /** @var \Illuminate\Database\Eloquent\Collection<int, MediaAsset> $originalAssets */
        $originalAssets = $media->mediaAssets()
            ->where('asset_type', AssetType::Original)
            ->get();
        $devAsset = $originalAssets->first(
            fn (MediaAsset $asset): bool => (bool) ($asset->metadata['dev_media'] ?? false),
        );
        if ($devAsset !== null && config('dev_media.enabled', false)) {
            $token = (string) ($devAsset->metadata['dev_media_token'] ?? config('dev_media.token', ''));
            if ($token !== '') {
                $base = rtrim((string) config('dev_media.public_base'), '/');
                $masterUrl = "{$base}/api/v1/dev-media/".rawurlencode($token);
            }
        }

        // Sign every child playlist and segment — signing only the master would
        // leave private HLS children anonymously fetchable (plan §11).
        $childUrls = [];
        foreach ($package as $asset) {
            $segments = $asset->metadata['segments'] ?? [];
            foreach ($segments as $segment) {
                $childUrls[] = [
                    'object_key' => $segment,
                    'url' => $this->storage->presignDownload($segment, $ttl),
                ];
            }
        }

        $audio = $media->mediaAssets()
            ->where('asset_type', AssetType::AudioRendition)
            ->where('status', 'succeeded')
            ->get();
        $video = $media->mediaAssets()
            ->where('asset_type', AssetType::VideoRendition)
            ->where('status', 'succeeded')
            ->get();

        $availableModes = [];
        if ($audio->isNotEmpty()) {
            $availableModes[] = 'audio';
        }
        if ($video->isNotEmpty()) {
            $availableModes[] = 'video';
        }
        if ($availableModes === []) {
            throw new PlaybackPackageUnavailable('No playable rendition is available.');
        }

        /** @var \Illuminate\Database\Eloquent\Collection<int, MediaAsset> $audio */
        $audio = $audio->values();
        /** @var \Illuminate\Database\Eloquent\Collection<int, MediaAsset> $video */
        $video = $video->values();
        /** @var Transcript|null $transcript */
        $transcript = $media->transcripts()->where('is_current', true)->first();

        return [
            'media_id' => $media->getKey(),
            'duration_ms' => $master->duration_ms ?? $media->duration_ms,
            'package_version' => $packageVersion,
            'available_modes' => $availableModes,
            'manifest' => [
                'url' => $masterUrl,
                'expires_in' => $ttl,
                'protected_children' => $childUrls,
            ],
            'audio_renditions' => $audio->map(fn (MediaAsset $asset): array => $this->rendition($asset))->values()->all(),
            'video_renditions' => $video->map(fn (MediaAsset $asset): array => $this->rendition($asset))->values()->all(),
            'transcript' => [
                'available' => $transcript !== null,
                'version' => $transcript?->version_number,
                'language' => $transcript?->language,
            ],
            'download_entitlement' => $media->publication_status === PublicationStatus::Published,
        ];
    }

    /** @return array<string, mixed> */
    private function rendition(MediaAsset $asset): array
    {
        return [
            'id' => $asset->object_key,
            'bitrate' => $asset->bitrate,
            'codec' => $asset->codec,
            'width' => $asset->width,
            'height' => $asset->height,
            'duration_ms' => $asset->duration_ms,
        ];
    }
}
