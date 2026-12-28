<?php

declare(strict_types=1);

namespace App\Domain\Media\Actions;

use App\Domain\Editorial\Actions\CreateSubmissionDraft;
use App\Domain\Media\Contracts\FfprobeInspector;
use App\Domain\Media\Services\HlsPackager;
use App\Domain\Media\Services\MediaValidator;
use App\Domain\Media\Services\RenditionPlanner;
use App\Domain\Media\Services\StageRecorder;
use App\Domain\Transcription\Actions\TranscribeMedia;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\AssetType;
use App\Enums\ProcessingStage;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\UploadSession;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Process;
use Illuminate\Support\Str;
use Throwable;

/**
 * End-to-end processing for one completed upload (plan §8.2):
 *
 *   probe (validates streams/size/duration, records immutable original)
 *     -> variant packaging (HLS audio/video renditions + manifests; real
 *        ffmpeg when available, planner records only as fallback)
 *     -> image extraction (preview GIF + thumbnail; same GenerateRenditions
 *        stage, failures isolated)
 *     -> lyrics/transcription (independent; failure never blocks variants)
 *     -> metadata extraction (probe tags + filename hints -> draft)
 *     -> editable submission draft (Draft state, PRIVATE)
 *
 * Every stage is idempotent via StageRecorder; re-running skips succeeded
 * stages. Publication is never touched here — approval publishes (plan §6).
 */
final class ProcessUploadedMedia
{
    public function __construct(
        private readonly FfprobeInspector $inspector,
        private readonly MediaValidator $validator,
        private readonly StageRecorder $stages,
        private readonly RenditionPlanner $planner,
        private readonly GenerateRenditions $renditions,
        private readonly TranscribeMedia $transcriber,
        private readonly CreateSubmissionDraft $drafts,
        private readonly StorageAdapter $storage,
        private readonly ?HlsPackager $packager = null,
    ) {}

    public function execute(UploadSession $upload): Media
    {
        $media = DB::transaction(function () use ($upload): Media {
            $existing = Media::query()
                ->where('owner_id', $upload->owner_id)
                ->whereHas('mediaAssets', fn ($q) => $q->where('object_key', $upload->verified_object_key ?? $upload->object_key))
                ->first();
            if ($existing !== null) {
                return $existing;
            }

            return Media::query()->create([
                'title' => $this->initialTitle($upload),
                'description' => null,
                'media_type' => $upload->intended_media_type,
                'duration_ms' => null,
                'primary_language' => null,
                'publication_status' => PublicationStatus::Draft,
                'owner_id' => $upload->owner_id,
            ]);
        });

        $objectKey = $upload->verified_object_key ?? $upload->object_key;

        // 1) Probe — real ffprobe via FfmpegProbeInspector (argv array).
        $probeAction = new ProbeAndValidateMedia($this->inspector, $this->validator, $this->stages);
        $original = $probeAction->execute($media, $objectKey, $upload->intended_media_type, $upload->getKey());
        $probe = $this->inspector->inspect($objectKey);

        $media->update([
            'duration_ms' => $probe->durationMs,
            'primary_language' => $probe->tags['language'] ?? null,
        ]);

        // 2) Variants + images (preview GIF/thumbnail inside GenerateRenditions).
        $audioProfiles = $this->planner->audioRenditions($probe);
        $videoProfiles = $this->planner->videoRenditions($probe);

        $packaged = [];
        if ($this->packager !== null) {
            try {
                $packaged = $this->packager->package($media, $original, $probe, $audioProfiles, $videoProfiles);
            } catch (Throwable $exception) {
                Log::warning('HLS packaging failed; falling back to planner records.', [
                    'media_id' => $media->getKey(),
                    'error' => $exception->getMessage(),
                ]);
                $packaged = $this->planOnlyVariants($probe, $audioProfiles, $videoProfiles);
            }
        } else {
            $packaged = $this->planOnlyVariants($probe, $audioProfiles, $videoProfiles);
        }

        $this->renditions->execute($media, $probe, $packaged);

        // Thumbnail/poster still (best-effort; preview GIF already covers video).
        $this->extractThumbnail($media, $original, $probe);

        // 3) Lyrics/transcription — independent; never blocks publication path.
        try {
            $this->transcriber->execute($media, $objectKey, $probe->durationMs);
        } catch (Throwable $exception) {
            Log::warning('Transcription failed (retryable); draft still created.', [
                'media_id' => $media->getKey(),
                'error' => $exception->getMessage(),
            ]);
        }

        // 4) Metadata extraction + editable draft (private until approved).
        $extracted = $this->extractedMetadata($upload, $probe);
        $suggestions = $this->machineSuggestions($probe, $upload);

        $this->drafts->execute($media, $upload->owner_id, $extracted, $suggestions, $upload->getKey());

        return $media->fresh();
    }

    /** @param list<array{id: string, bitrate: int}> $audio @param list<array{id: string, height: int, bitrate: int}> $video @return list<array{id: string, duration_ms: int, segments: list<string>}> */
    private function planOnlyVariants(object $probe, array $audio, array $video): array
    {
        $variants = [];
        foreach ($audio as $profile) {
            $variants[] = ['id' => $profile['id'], 'duration_ms' => $probe->durationMs, 'segments' => ["{$profile['id']}-seg-000.ts"]];
        }
        foreach ($video as $profile) {
            $variants[] = ['id' => $profile['id'], 'duration_ms' => $probe->durationMs, 'segments' => ["{$profile['id']}-seg-000.ts"]];
        }

        return $variants === []
            ? [['id' => 'audio-64', 'duration_ms' => $probe->durationMs, 'segments' => ['audio-64-seg-000.ts']]]
            : $variants;
    }

    private function extractThumbnail(Media $media, MediaAsset $original, object $probe): void
    {
        if ($this->stages->isSucceeded($media->getKey(), ProcessingStage::Thumbnail)) {
            return;
        }
        $stage = $this->stages->begin($media->getKey(), ProcessingStage::Thumbnail, idempotencyKey: "thumbnail:{$media->getKey()}");

        try {
            $tmpDir = storage_path('app/tmp/thumbnail/'.$media->getKey());
            if (! is_dir($tmpDir)) {
                mkdir($tmpDir, 0755, true);
            }
            $sourcePath = $tmpDir.'/source';
            $thumbPath = $tmpDir.'/thumb.jpg';
            $this->storage->downloadToFile($original->object_key, $sourcePath);

            $ffmpeg = (string) config('media.ffmpeg_path', 'ffmpeg');
            if (($probe->videoStreams ?? []) !== []) {
                $result = Process::timeout(120)->run([
                    $ffmpeg, '-y', '-i', $sourcePath,
                    '-ss', '00:00:01', '-frames:v', '1', '-q:v', '3',
                    $thumbPath,
                ]);
            } else {
                // Audio: fabricate a simple cover placeholder via ffmpeg lavfi.
                $result = Process::timeout(60)->run([
                    $ffmpeg, '-y', '-f', 'lavfi', '-i', 'color=c=0x190822:s=640x640',
                    '-frames:v', '1', '-q:v', '3', $thumbPath,
                ]);
            }

            if (! $result->successful() || ! is_file($thumbPath)) {
                throw new \RuntimeException('thumbnail extraction failed (exit '.$result->exitCode().')');
            }

            $objectKey = "packages/v1/{$media->getKey()}/thumbnail.jpg";
            $head = $this->storage->putObjectFromFile($objectKey, $thumbPath, 'image/jpeg');
            MediaAsset::query()->create([
                'media_id' => $media->getKey(),
                'asset_type' => AssetType::Thumbnail,
                'storage_disk' => 'private',
                'object_key' => $objectKey,
                'mime_type' => 'image/jpeg',
                'width' => 640,
                'height' => 640,
                'size_bytes' => $head['size'],
                'checksum' => $head['checksum'],
                'status' => 'succeeded',
                'source_asset_id' => $original->getKey(),
                'package_version' => 'v1',
                'metadata' => ['extracted_at' => now()->toISOString()],
            ]);
            $this->stages->succeed($stage, ['asset_type' => AssetType::Thumbnail->value]);
        } catch (Throwable $exception) {
            $this->stages->fail($stage, 'thumbnail', Str::limit($exception->getMessage(), 500));
            Log::warning('Thumbnail extraction failed (retryable).', [
                'media_id' => $media->getKey(),
                'error' => $exception->getMessage(),
            ]);
        } finally {
            foreach (glob(storage_path('app/tmp/thumbnail/'.$media->getKey()).'/*') ?: [] as $file) {
                if (is_file($file)) {
                    unlink($file);
                }
            }
        }
    }

    private function initialTitle(UploadSession $upload): string
    {
        $filename = pathinfo($upload->original_filename, PATHINFO_FILENAME);
        $title = trim(str_replace(['_', '-'], ' ', $filename));

        return $title !== '' ? $title : 'Untitled upload';
    }

    /**
     * @return array<string, mixed>
     */
    private function extractedMetadata(UploadSession $upload, object $probe): array
    {
        $tags = $probe->tags ?? [];
        $extracted = [
            'title' => $this->initialTitle($upload),
            'duration_ms' => $probe->durationMs,
            'format' => $probe->format,
            'audio_codec' => $probe->audioCodec,
            'streams' => [
                'audio' => $probe->audioStreams ?? [],
                'video' => $probe->videoStreams ?? [],
            ],
        ];
        foreach (['title', 'artist', 'album', 'year', 'genre', 'composer', 'language'] as $key) {
            if (! empty($tags[$key])) {
                $extracted[$key] = $tags[$key];
            }
        }

        return $extracted;
    }

    /**
     * @return array<string, mixed>
     */
    private function machineSuggestions(object $probe, UploadSession $upload): array
    {
        $tags = $probe->tags ?? [];
        $suggestions = [];
        $artist = $tags['artist'] ?? null;
        if (is_string($artist) && trim($artist) !== '') {
            $suggestions['artists'] = [$artist];
        }
        // Filename-derived guess (never trusted as confirmed metadata).
        $suggestions['filename'] = $upload->original_filename;

        return $suggestions;
    }
}
