<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Actions;

use App\Domain\Media\Services\StageRecorder;
use App\Domain\Transcription\Contracts\Transcriber;
use App\Domain\Transcription\Services\ChunkPlanner;
use App\Domain\Transcription\Services\ChunkResultMerger;
use App\Domain\Transcription\Services\TranscriptVersioner;
use App\Enums\ProcessingStage;
use App\Models\Media;
use App\Models\Transcript;
use RuntimeException;

/** Chunked, independently retryable transcription that never overwrites raw output. */
final class TranscribeMedia
{
    public function __construct(
        private readonly Transcriber $transcriber,
        private readonly ChunkPlanner $chunks,
        private readonly ChunkResultMerger $merger,
        private readonly TranscriptVersioner $versioner,
        private readonly StageRecorder $stages,
    ) {}

    public function execute(Media $media, string $audioPath, int $durationMs): Transcript
    {
        $existing = Transcript::query()
            ->where('media_id', $media->getKey())
            ->where('source_type', 'machine')
            ->first();
        if ($existing !== null) {
            return $existing;
        }

        $stage = $this->stages->begin(
            $media->getKey(),
            ProcessingStage::Transcription,
            idempotencyKey: "transcribe:{$media->getKey()}",
        );

        try {
            $plan = $this->chunks->plan($durationMs);
            $results = [];
            foreach ($plan as $chunk) {
                $results[] = $this->transcriber->transcribe($audioPath.'#part='.$chunk['index']);
            }

            $merged = $this->merger->merge($plan, $results, $durationMs);

            $transcript = $this->versioner->createMachineVersion(
                $media->getKey(),
                $merged->language,
                $this->transcriber->modelName(),
                $this->transcriber->modelVersion(),
                ['chunk_ms' => 30000, 'overlap_ms' => 2000],
            );
            $this->versioner->storeSegments($transcript, $merged->segments, $durationMs);
        } catch (RuntimeException $exception) {
            $this->stages->fail($stage, 'transcription', $exception->getMessage());
            throw $exception;
        }

        $this->stages->succeed($stage, ['transcript_id' => $transcript->getKey()]);

        // Phase 8 rebuilds search documents from this version via the outbox.
        return $transcript;
    }
}
