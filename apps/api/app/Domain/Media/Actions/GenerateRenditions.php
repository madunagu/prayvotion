<?php

declare(strict_types=1);

namespace App\Domain\Media\Actions;

use App\Domain\Media\Contracts\PreviewGifGenerator;
use App\Domain\Media\Services\HlsManifestValidator;
use App\Domain\Media\Services\PreviewGifSegments;
use App\Domain\Media\Services\ProbeResult;
use App\Domain\Media\Services\RenditionPlanner;
use App\Domain\Media\Services\StageRecorder;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\AssetType;
use App\Enums\ProcessingStage;
use App\Models\Media;
use App\Models\MediaAsset;
use Illuminate\Support\Str;
use Throwable;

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
        private readonly ?StorageAdapter $storage = null,
        private readonly ?PreviewGifGenerator $previewGifGenerator = null,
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

            // Animated preview GIF for feed cards, rendered from random
            // segments of the original with ffmpeg (see PreviewGifGenerator).
            // Bytes are stored via the storage adapter; a failure here fails
            // only this stage (retryable) and never discards other stages.
            $previewStage = ProcessingStage::PreviewGif;
            if (! $this->stages->isSucceeded($media->getKey(), $previewStage)) {
                $stage = $this->stages->begin($media->getKey(), $previewStage, idempotencyKey: "preview-gif:{$media->getKey()}");
                $objectKey = "packages/{$packageVersion}/{$media->getKey()}/preview.gif";
                $tmpDir = storage_path('app/tmp/preview-gif/'.$media->getKey());
                $sourcePath = $tmpDir.'/source';
                $destinationPath = $tmpDir.'/preview.gif';

                try {
                    $storage = $this->storage ?? app(StorageAdapter::class);
                    $generator = $this->previewGifGenerator ?? app(PreviewGifGenerator::class);

                    if (! is_dir($tmpDir)) {
                        mkdir($tmpDir, 0755, true);
                    }

                    $storage->downloadToFile($original->object_key, $sourcePath);
                    $segments = PreviewGifSegments::startsFor($probe->durationMs, $media->getKey());
                    $result = $generator->generate($sourcePath, $destinationPath, $probe, $segments);
                    $head = $storage->putObjectFromFile($objectKey, $destinationPath, 'image/gif');

                    MediaAsset::query()->create([
                        'media_id' => $media->getKey(),
                        'asset_type' => AssetType::PreviewGif,
                        'storage_disk' => 'private',
                        'object_key' => $objectKey,
                        'mime_type' => 'image/gif',
                        'width' => $result['width'],
                        'height' => $result['height'],
                        'size_bytes' => $head['size'],
                        'checksum' => $head['checksum'],
                        'duration_ms' => 3000,
                        'status' => 'succeeded',
                        'source_asset_id' => $original->getKey(),
                        'package_version' => $packageVersion,
                        'metadata' => [
                            'fps' => $result['fps'],
                            'segments_ms' => $result['segments_ms'],
                            'segment_ms' => PreviewGifSegments::SEGMENT_MS,
                            'duration_ms' => 3000,
                            'ffmpeg' => 'trim+fps=10,scale=480:-1,palettegen/paletteuse',
                        ],
                    ]);
                    $this->stages->succeed($stage, [
                        'asset_type' => AssetType::PreviewGif->value,
                        'segments_ms' => $segments,
                        'size_bytes' => $head['size'],
                    ]);
                } catch (Throwable $exception) {
                    $this->stages->fail(
                        $stage,
                        'preview_gif',
                        Str::limit($exception->getMessage(), 500),
                    );
                } finally {
                    foreach ([$sourcePath, $destinationPath] as $tempFile) {
                        if (is_file($tempFile)) {
                            unlink($tempFile);
                        }
                    }
                }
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
