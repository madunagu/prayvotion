<?php

declare(strict_types=1);

namespace App\Domain\Downloads\Services;

use App\Domain\DevMedia\Services\LocalDevMediaCatalog;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\AssetType;
use App\Enums\PublicationStatus;
use App\Models\DownloadEntitlement;
use App\Models\Media;
use App\Models\MediaAsset;
use RuntimeException;

/** Authorises downloads and issues short-lived signed URLs for a chosen rendition. */
final class DownloadService
{
    public function __construct(private readonly StorageAdapter $storage) {}

    /** @return array<string, mixed> */
    public function descriptor(Media $media, string $mode, ?string $renditionId, bool $dataSaver): array
    {
        if (! config('downloads.offline_enabled', true)) {
            throw new RuntimeException('Offline downloads are not enabled.');
        }
        if ($media->publication_status !== PublicationStatus::Published) {
            throw new RuntimeException('Only published media can be downloaded.');
        }

        $entitlement = DownloadEntitlement::query()->firstOrCreate(
            ['user_id' => $media->owner_id, 'media_id' => $media->getKey()],
            ['status' => 'active', 'granted_at' => now()],
        );
        if ($entitlement->status !== 'active' || ($entitlement->expires_at !== null && $entitlement->expires_at->isPast())) {
            throw new RuntimeException('Download entitlement is not active.');
        }

        $query = $media->mediaAssets()
            ->where('status', 'succeeded')
            ->where('asset_type', $mode === 'video' ? AssetType::VideoRendition : AssetType::AudioRendition);
        if ($dataSaver) {
            $query->orderBy('bitrate');
        }

        /** @var MediaAsset|null $asset */
        $asset = $renditionId !== null
            ? (clone $query)->where('object_key', $renditionId)->first()
            : $query->first();

        if ($asset === null) {
            throw new RuntimeException('The requested rendition is not available for download.');
        }

        $ttl = (int) config('downloads.url_ttl_seconds');
        $url = $this->storage->presignDownload($asset->object_key, $ttl);

        // Dev-only local library assets use `dev:<stem>` keys served by the
        // tokenized /dev-media/{token} route rather than object storage.
        if ($asset->storage_disk === 'local_dev'
            && str_starts_with((string) $asset->object_key, 'dev:')) {
            $originalMeta = $media->mediaAssets()
                ->where('asset_type', AssetType::Original)
                ->value('metadata');
            $token = $asset->metadata['dev_media_token']
                ?? (is_array($originalMeta) ? ($originalMeta['dev_media_token'] ?? null) : null);
            if (! is_string($token)) {
                // Older dev-seed rows predate dev_media_token in metadata; the
                // token is deterministic from the allow-listed stem.
                $stem = pathinfo(substr((string) $asset->object_key, 4), PATHINFO_FILENAME);
                $token = hash_hmac('sha256', strtolower($stem), (string) config('dev_media.token', ''));
            }
            $catalog = new LocalDevMediaCatalog;
            $track = $catalog->findByToken($token);
            abort_unless(config('dev_media.enabled', false) && $track !== null && is_file((string) $track['path']), 404);
            $url = rtrim((string) config('dev_media.public_base', config('app.url')), '/')
                .'/api/v1/dev-media/'.$token;
        }

        return [
            'media_id' => $media->getKey(),
            'mode' => $mode,
            'rendition_id' => $asset->object_key,
            'bitrate' => $asset->bitrate,
            'size_bytes' => $asset->size_bytes ?? $media->mediaAssets()
                ->where('asset_type', AssetType::Original)
                ->value('size_bytes'),
            'checksum' => $asset->checksum,
            'url' => $url,
            'expires_in' => $ttl,
        ];
    }
}
