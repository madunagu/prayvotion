<?php

declare(strict_types=1);

namespace App\Domain\Discovery\Services;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\AssetType;
use App\Models\Devotional;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\PostImage;
use App\Models\WrittenPost;
use Illuminate\Database\Eloquent\Collection;

/** Resolves public image URLs without exposing private object keys. */
final class ContentPresentationService
{
    public function __construct(private readonly StorageAdapter $storage) {}

    /** @return list<array{id: string, url: string, caption: ?string, alt_text: ?string, sequence: int}> */
    public function postImages(WrittenPost $post): array
    {
        /** @var Collection<int, PostImage> $images */
        $images = $post->images;

        return $images->map(fn (PostImage $image): array => [
            'id' => $image->getKey(),
            'url' => $this->imageUrl($image->image_url, $image->image_object_key),
            'caption' => $image->caption,
            'alt_text' => $image->alt_text ?? $post->title,
            'sequence' => $image->sequence,
        ])->values()->all();
    }

    public function thumbnailUrl(WrittenPost $post): ?string
    {
        /** @var PostImage|null $first */
        $first = $post->images->first();

        return $first === null ? null : $this->imageUrl($first->image_url, $first->image_object_key);
    }

    public function devotionalImageUrl(Devotional $devotional): ?string
    {
        return $this->imageUrl($devotional->image_url, $devotional->image_object_key);
    }

    /** Short-lived signed URL for a media-derived image asset (gif/thumbnail). */
    public function mediaAssetUrl(Media $media, AssetType $type): ?string
    {
        /** @var MediaAsset|null $asset */
        $asset = MediaAsset::query()
            ->where('media_id', $media->getKey())
            ->where('asset_type', $type->value)
            ->where('status', 'succeeded')
            ->latest('created_at')
            ->first();

        if ($asset === null) {
            return null;
        }

        return $this->storage->presignDownload(
            $asset->object_key,
            (int) config('uploads.presigned_url_ttl_seconds', 600),
        );
    }

    public function mediaPreviewGifUrl(Media $media): ?string
    {
        return $this->mediaAssetUrl($media, AssetType::PreviewGif);
    }

    public function mediaThumbnailUrl(Media $media): ?string
    {
        return $this->mediaAssetUrl($media, AssetType::Thumbnail);
    }

    private function imageUrl(?string $publicUrl, ?string $objectKey): ?string
    {
        if ($publicUrl !== null && $publicUrl !== '') {
            return str_starts_with($publicUrl, 'http') ? $publicUrl : url($publicUrl);
        }
        if ($objectKey !== null && $objectKey !== '') {
            return $this->storage->presignDownload($objectKey, (int) config('uploads.presigned_url_ttl_seconds', 600));
        }

        return null;
    }
}
