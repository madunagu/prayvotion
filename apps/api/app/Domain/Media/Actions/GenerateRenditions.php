<?php

declare(strict_types=1);

namespace App\Domain\Media\Actions;

use App\Domain\Media\Services\HlsManifestValidator;
use App\Domain\Media\Services\ProbeResult;
use App\Domain\Media\Services\RenditionPlanner;
use App\Domain\Media\Services\StageRecorder;
use App\Enums\AssetType;
use App\Enums\ProcessingStage;
use App\Models\Media;
use App\Models\MediaAsset;

/**
 * Plans versioned renditions and records them. A failure in one stage never
 * discards successful outputs from other stages; each stage is independently
 * retryable and skipped when already succeeded.
 */
final class GenerateRenditions
{
    public function __construct(
        private readonly RenditionPlanner $planner,
        private readonly HlsManifestValidator $manifests,
        private readonly StageRecorder $stages,
    ) {}

    /** @param list<array{id: string, duration_ms: int, segments: list<string>}> $packagedVariants */
    public function execute(Media $media, ProbeResult $probe, array $packagedVariants, string $packageVersion = 'v1'): array
    {
        $this->manifests->assertValid($packagedVariants, $probe->durationMs);

        $original = MediaAsset::query()
            ->where('media_id', $media->getKey())
            ->where('asset_type', AssetType::Original)
            ->firstOrFail();

        $created = [];

        // Audio renditions (always produced for video sources too).
        $audioStage = ProcessingStage::AudioRenditions;
        if (! $this->stages->isSucceeded($media->getKey(), $audioStage)) {
            $stage = $this->stages->begin($media->getKey(), $audioStage, idempotencyKey: "audio:{$media->getKey()}");
            foreach ($this->planner->audioRenditions($probe) as $profile) {
                $created[] = $this->recordAsset($media, $original, AssetType::AudioRendition, $profile, $packageVersion);
            }
            $this->stages->succeed($stage, ['count' => count($created)]);
        }

        // Video renditions (source-appropriate only; no upscaling).
        if ($probe->videoStreams !== []) {
            $videoStage = ProcessingStage::VideoRenditions;
            if (! $this->stages->isSucceeded($media->getKey(), $videoStage)) {
                $stage = $this->stages->begin($media->getKey(), $videoStage, idempotencyKey: "video:{$media->getKey()}");
                $count = 0;
                foreach ($this->planner->videoRenditions($probe) as $profile) {
                    $this->recordAsset($media, $original, AssetType::VideoRendition, $profile, $packageVersion);
                    $count++;
                }
                $this->stages->succeed($stage, ['count' => $count]);
            }
        }

        // Packaging manifests.
        $packageStage = ProcessingStage::HlsPackaging;
        if (! $this->stages->isSucceeded($media->getKey(), $packageStage)) {
            $stage = $this->stages->begin($media->getKey(), $packageStage, idempotencyKey: "hls:{$media->getKey()}");
            foreach ($packagedVariants as $variant) {
                MediaAsset::query()->create([
                    'media_id' => $media->getKey(),
                    'asset_type' => AssetType::Manifest,
                    'storage_disk' => 'private',
                    'object_key' => "packages/{$packageVersion}/{$media->getKey()}/{$variant['id']}.m3u8",
                    'mime_type' => 'application/vnd.apple.mpegurl',
                    'duration_ms' => $variant['duration_ms'],
                    'status' => 'succeeded',
                    'source_asset_id' => $original->getKey(),
                    'package_version' => $packageVersion,
                    'metadata' => ['segments' => $variant['segments']],
                ]);
            }
            $this->stages->succeed($stage, ['variants' => count($packagedVariants)]);
        }

        return $created;
    }

    private function recordAsset(Media $media, MediaAsset $original, AssetType $type, array $profile, string $packageVersion): MediaAsset
    {
        return MediaAsset::query()->create([
            'media_id' => $media->getKey(),
            'asset_type' => $type,
            'storage_disk' => 'private',
            'object_key' => "packages/{$packageVersion}/{$media->getKey()}/{$profile['id']}.mp4",
            'mime_type' => $type === AssetType::AudioRendition ? 'audio/mp4' : 'video/mp4',
            'codec' => $profile['codec'] ?? 'h264',
            'bitrate' => $profile['bitrate'] ?? null,
            'width' => $profile['height'] ?? null,
            'status' => 'succeeded',
            'source_asset_id' => $original->getKey(),
            'package_version' => $packageVersion,
        ]);
    }
}
