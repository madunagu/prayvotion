<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\MediaProcessingStage;
use App\Models\MediaSubmission;
use App\Models\Transcript;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Cascaded processing status for one media item: probe -> variants/images
 * (video/audio renditions, preview GIF, thumbnail) -> transcription (lyrics)
 * -> draft -> review. Owner/reviewer only (MediaPolicy::view). This is the
 * single source the mobile My Uploads cascade and admin review queue read.
 */
final class MediaCascadeController extends Controller
{
    public function __invoke(Request $request, Media $media): JsonResponse
    {
        $this->authorize('view', $media);

        /** @var Collection<int, MediaProcessingStage> $stageModels */
        $stageModels = MediaProcessingStage::query()
            ->where('media_id', $media->getKey())
            ->orderBy('created_at')
            ->get();
        $stages = $stageModels
            ->map(fn (MediaProcessingStage $stage): array => [
                'stage' => $stage->stage->value,
                'state' => $stage->state->value,
                'attempt' => $stage->attempt,
                'progress' => $stage->progress,
                'error_category' => $stage->error_category,
                'error_detail' => $stage->error_detail,
                'finished_at' => $stage->finished_at?->toISOString(),
            ])
            ->values()
            ->all();

        $submission = MediaSubmission::query()
            ->where('media_id', $media->getKey())
            ->latest()
            ->first();

        /** @var Collection<int, MediaAsset> $assetModels */
        $assetModels = $media->mediaAssets()
            ->orderByDesc('created_at')
            ->get();
        $assets = $assetModels
            ->map(fn (MediaAsset $asset): array => [
                'id' => $asset->getKey(),
                'type' => $asset->asset_type->value,
                'status' => $asset->getAttribute('status'),
                'mime_type' => $asset->getAttribute('mime_type'),
                'bitrate' => $asset->getAttribute('bitrate'),
                'width' => $asset->getAttribute('width'),
                'height' => $asset->getAttribute('height'),
                'size_bytes' => $asset->getAttribute('size_bytes'),
                'duration_ms' => $asset->getAttribute('duration_ms'),
                'package_version' => $asset->getAttribute('package_version'),
            ])
            ->values()
            ->all();

        /** @var Transcript|null $transcript */
        $transcript = $media->transcripts()->where('is_current', true)->first();

        return response()->json(['data' => [
            'media_id' => $media->getKey(),
            'title' => $media->title,
            'media_type' => $media->media_type,
            'duration_ms' => $media->duration_ms,
            'publication_status' => $media->publication_status->value,
            'is_public' => $media->isPublic(),
            'stages' => $stages,
            'assets' => $assets,
            'counts' => [
                'audio_renditions' => $media->mediaAssets()->where('asset_type', 'audio_rendition')->count(),
                'video_renditions' => $media->mediaAssets()->where('asset_type', 'video_rendition')->count(),
                'manifests' => $media->mediaAssets()->where('asset_type', 'manifest')->count(),
                'thumbnails' => $media->mediaAssets()->where('asset_type', 'thumbnail')->count(),
                'preview_gifs' => $media->mediaAssets()->where('asset_type', 'preview_gif')->count(),
            ],
            'transcript' => $transcript === null ? null : [
                'id' => $transcript->getKey(),
                'version' => $transcript->getAttribute('version_number'),
                'language' => $transcript->getAttribute('language'),
                'source_type' => $transcript->getAttribute('source_type')->value ?? $transcript->getAttribute('source_type'),
                'machine_generated' => $transcript->getAttribute('source_type')->value === 'machine',
                'segments' => $transcript->segments()->count(),
            ],
            'submission' => $submission === null ? null : [
                'id' => $submission->getKey(),
                'editorial_status' => $submission->getAttribute('editorial_status')?->value,
                'version_number' => $submission->getAttribute('version_number'),
                'is_publicly_visible' => $submission->isPubliclyVisible(),
                'rejection_reason' => $submission->rejection_reason,
            ],
        ]]);
    }
}
