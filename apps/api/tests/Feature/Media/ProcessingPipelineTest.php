<?php

declare(strict_types=1);

namespace Tests\Feature\Media;

use App\Domain\Media\Actions\GenerateRenditions;
use App\Domain\Media\Actions\ProbeAndValidateMedia;
use App\Domain\Media\Services\FakeFfprobeInspector;
use App\Domain\Media\Services\FakePreviewGifGenerator;
use App\Domain\Media\Services\HlsManifestValidator;
use App\Domain\Media\Services\MediaValidator;
use App\Domain\Media\Services\ProbeResult;
use App\Domain\Media\Services\RenditionPlanner;
use App\Domain\Media\Services\StageRecorder;
use App\Domain\Transcription\Actions\TranscribeMedia;
use App\Domain\Transcription\Contracts\Transcriber;
use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\Services\ChunkPlanner;
use App\Domain\Transcription\Services\ChunkResultMerger;
use App\Domain\Transcription\Services\FakeTranscriber;
use App\Domain\Transcription\Services\TranscriptVersioner;
use App\Domain\Transcription\TranscriptionResult;
use App\Domain\Uploads\Adapters\FakeStorageAdapter;
use App\Enums\AssetType;
use App\Enums\ProcessingStage;
use App\Enums\ProcessingState;
use App\Models\Media;
use Illuminate\Foundation\Testing\RefreshDatabase;
use RuntimeException;
use Tests\TestCase;

class ProcessingPipelineTest extends TestCase
{
    use RefreshDatabase;

    private function probe(): ProbeResult
    {
        return new ProbeResult('mov,mp4', 60_000, 5_000_000, ['aac'], ['h264'], 2, width: 1280, height: 720, audioCodec: 'aac');
    }

    public function test_probe_records_original_and_is_idempotent(): void
    {
        $media = Media::factory()->create();
        $inspector = new FakeFfprobeInspector;
        $inspector->register('private/original.mp4', $this->probe());
        $action = new ProbeAndValidateMedia(
            $inspector,
            new MediaValidator(3_600_000, 1_000_000_000, 10, 4096),
            new StageRecorder,
        );

        $first = $action->execute($media, 'private/original.mp4', 'video');
        $second = $action->execute($media, 'private/original.mp4', 'video');

        $this->assertSame($first->getKey(), $second->getKey());
        $this->assertSame(1, $media->mediaAssets()->where('asset_type', AssetType::Original)->count());
        $this->assertDatabaseHas('media_processing_stages', [
            'media_id' => $media->getKey(),
            'stage' => ProcessingStage::Probe->value,
            'state' => ProcessingState::Succeeded->value,
        ]);
        $this->assertSame(60_000, $first->duration_ms);
    }

    public function test_failed_validation_records_permanent_failure(): void
    {
        $media = Media::factory()->create();
        $inspector = new FakeFfprobeInspector;
        $inspector->register('private/bad.mp4', new ProbeResult('mov', 60_000, 100, [], ['h264'], 30));
        $action = new ProbeAndValidateMedia(
            $inspector,
            new MediaValidator(3_600_000, 1_000_000_000, 10, 4096),
            new StageRecorder,
        );

        try {
            $action->execute($media, 'private/bad.mp4', 'video');
            $this->fail('Expected validation to fail');
        } catch (RuntimeException) {
            // expected
        }

        $this->assertDatabaseHas('media_processing_stages', [
            'stage' => ProcessingStage::Probe->value,
            'state' => ProcessingState::PermanentFailed->value,
            'error_category' => 'validation',
        ]);
        $this->assertSame(0, $media->mediaAssets()->count());
    }

    public function test_rendition_generation_is_independent_and_skips_succeeded_stages(): void
    {
        $media = Media::factory()->create();
        $inspector = new FakeFfprobeInspector;
        $inspector->register('private/o.mp4', $this->probe());
        $probeAction = new ProbeAndValidateMedia(
            $inspector,
            new MediaValidator(3_600_000, 1_000_000_000, 10, 4096),
            new StageRecorder,
        );
        $original = $probeAction->execute($media, 'private/o.mp4', 'video');

        $recorder = new StageRecorder;
        $storage = new FakeStorageAdapter;
        $storage->seedObject('private/o.mp4', 5_000_000, 'seeded');
        $action = new GenerateRenditions(
            new RenditionPlanner,
            new HlsManifestValidator,
            $recorder,
            $storage,
            new FakePreviewGifGenerator,
        );
        $variants = [
            ['id' => 'audio-96', 'duration_ms' => 60_000, 'segments' => ['a0.ts']],
            ['id' => 'video-720', 'duration_ms' => 60_000, 'segments' => ['v0.ts']],
        ];

        $action->execute($media, $this->probe(), $variants);
        $audioCount = $media->mediaAssets()->where('asset_type', AssetType::AudioRendition)->count();
        $videoCount = $media->mediaAssets()->where('asset_type', AssetType::VideoRendition)->count();
        $this->assertGreaterThan(0, $audioCount);
        $this->assertGreaterThan(0, $videoCount);

        // Video sources also get one animated preview GIF for feed cards,
        // stored via the storage adapter with segment metadata.
        $previewCount = $media->mediaAssets()->where('asset_type', AssetType::PreviewGif)->count();
        $this->assertSame(1, $previewCount);
        $previewAsset = $media->mediaAssets()
            ->where('asset_type', AssetType::PreviewGif)
            ->firstOrFail();
        $this->assertNotEmpty($previewAsset->size_bytes);
        $this->assertSame('packages/v1/'.$media->getKey().'/preview.gif', $previewAsset->object_key);
        $this->assertCount(5, $previewAsset->metadata['segments_ms'] ?? []);
        $this->assertDatabaseHas('media_processing_stages', [
            'media_id' => $media->getKey(),
            'stage' => ProcessingStage::PreviewGif->value,
            'state' => ProcessingState::Succeeded->value,
        ]);

        // Re-running must not duplicate assets (stages already succeeded).
        $action->execute($media, $this->probe(), $variants);
        $this->assertSame($audioCount, $media->mediaAssets()->where('asset_type', AssetType::AudioRendition)->count());
        $this->assertSame($videoCount, $media->mediaAssets()->where('asset_type', AssetType::VideoRendition)->count());
        $this->assertSame(1, $media->mediaAssets()->where('asset_type', AssetType::PreviewGif)->count());
        $this->assertSame(1, $media->mediaAssets()->where('asset_type', AssetType::Original)->count());
    }

    public function test_hls_manifest_failure_does_not_create_rendition_assets(): void
    {
        $media = Media::factory()->create();
        $action = new GenerateRenditions(new RenditionPlanner, new HlsManifestValidator, new StageRecorder);

        try {
            $action->execute($media, $this->probe(), [
                ['id' => 'audio', 'duration_ms' => 30_000, 'segments' => ['a.ts']],
            ]);
            $this->fail('Expected manifest validation to fail');
        } catch (RuntimeException) {
            // expected
        }

        $this->assertSame(0, $media->mediaAssets()->where('asset_type', AssetType::AudioRendition)->count());
    }

    public function test_transcription_is_idempotent_and_preserves_chunk_offsets(): void
    {
        $media = Media::factory()->create(['duration_ms' => 60_000]);
        $transcriber = new FakeTranscriber;
        $transcriber->register('audio.mp4#part=0', new TranscriptionResult('en', [
            new RawSegment(1000, 2000, 'first', 0.9, 'speech'),
        ]));
        $transcriber->register('audio.mp4#part=1', new TranscriptionResult('en', [
            new RawSegment(1000, 2000, 'second', 0.9, 'sung_lyric'),
        ]));
        $transcriber->register('audio.mp4#part=2', new TranscriptionResult('en', []));

        $action = new TranscribeMedia(
            $transcriber,
            new ChunkPlanner(30_000, 2_000),
            new ChunkResultMerger,
            new TranscriptVersioner,
            new StageRecorder,
        );

        $transcript = $action->execute($media, 'audio.mp4', 60_000);
        $again = $action->execute($media, 'audio.mp4', 60_000);

        $this->assertSame($transcript->getKey(), $again->getKey());
        $segments = $transcript->segments()->orderBy('sequence')->get();
        $this->assertCount(2, $segments);
        $this->assertSame(1_000, $segments[0]->start_ms);
        $this->assertSame(29_000, $segments[1]->start_ms, 'Second chunk offset (28s) + 1s = 29s');
        $this->assertDatabaseHas('media_processing_stages', [
            'stage' => ProcessingStage::Transcription->value,
            'state' => ProcessingState::Succeeded->value,
        ]);
    }

    public function test_transcription_failure_is_retryable_and_does_not_touch_encoding(): void
    {
        $media = Media::factory()->create(['duration_ms' => 10_000]);
        $action = new TranscribeMedia(
            new class implements Transcriber
            {
                public function transcribe(string $audioPath, string $language = 'auto'): TranscriptionResult
                {
                    throw new RuntimeException('model unavailable');
                }

                public function modelName(): string
                {
                    return 'broken';
                }

                public function modelVersion(): string
                {
                    return 'v1';
                }
            },
            new ChunkPlanner(30_000, 2_000),
            new ChunkResultMerger,
            new TranscriptVersioner,
            new StageRecorder,
        );

        try {
            $action->execute($media, 'audio.mp4', 10_000);
            $this->fail('Expected transcription to fail');
        } catch (RuntimeException) {
            // expected
        }

        $this->assertDatabaseHas('media_processing_stages', [
            'stage' => ProcessingStage::Transcription->value,
            'state' => ProcessingState::RetryableFailed->value,
            'error_category' => 'transcription',
        ]);
        $this->assertSame(0, $media->transcripts()->count());
    }
}
