<?php

declare(strict_types=1);

namespace App\Domain\Media\Actions;

use App\Domain\Media\Contracts\FfprobeInspector;
use App\Domain\Media\Services\MediaValidator;
use App\Domain\Media\Services\StageRecorder;
use App\Enums\AssetType;
use App\Enums\ProcessingStage;
use App\Models\Media;
use App\Models\MediaAsset;
use RuntimeException;

/** Isolated probing stage: records the immutable private original and trusted metadata. */
final class ProbeAndValidateMedia
{
    public function __construct(
        private readonly FfprobeInspector $inspector,
        private readonly MediaValidator $validator,
        private readonly StageRecorder $stages,
    ) {}

    public function execute(Media $media, string $objectKey, string $intendedType, ?string $uploadId = null): MediaAsset
    {
        $existing = MediaAsset::query()
            ->where('media_id', $media->getKey())
            ->where('asset_type', AssetType::Original)
            ->first();
        if ($existing !== null) {
            return $existing;
        }

        $stage = $this->stages->begin(
            $media->getKey(),
            ProcessingStage::Probe,
            idempotencyKey: "probe:{$media->getKey()}",
            uploadId: $uploadId,
        );

        try {
            $probe = $this->inspector->inspect($objectKey);
            $this->validator->validate($probe, $intendedType);
        } catch (RuntimeException $exception) {
            $this->stages->fail($stage, 'validation', $exception->getMessage(), permanent: true);
            throw $exception;
        }

        $asset = MediaAsset::query()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::Original,
            'storage_disk' => 'private',
            'object_key' => $objectKey,
            'mime_type' => $probe->format,
            'codec' => $probe->audioCodec,
            'width' => $probe->width,
            'height' => $probe->height,
            'bitrate' => null,
            'size_bytes' => $probe->sizeBytes,
            'duration_ms' => $probe->durationMs,
            'status' => 'succeeded',
            'metadata' => [
                'stream_count' => $probe->streamCount,
                'audio_streams' => $probe->audioStreams,
                'video_streams' => $probe->videoStreams,
                'rotation' => $probe->rotation,
                'frame_rate' => $probe->frameRate,
            ],
        ]);

        $this->stages->succeed($stage, ['asset_id' => $asset->getKey(), 'duration_ms' => $probe->durationMs]);

        return $asset;
    }
}
