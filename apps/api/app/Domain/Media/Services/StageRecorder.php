<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use App\Enums\ProcessingStage as StageEnum;
use App\Enums\ProcessingState;
use App\Models\MediaProcessingStage;

/** Idempotent per-stage tracking. Idempotency keys prevent duplicate stage work. */
final class StageRecorder
{
    public function begin(
        string $mediaId,
        StageEnum $stage,
        ?string $idempotencyKey = null,
        ?string $uploadId = null,
        ?string $correlationId = null,
    ): MediaProcessingStage {
        $existing = null;
        if ($idempotencyKey !== null) {
            $existing = MediaProcessingStage::query()
                ->where('media_id', $mediaId)
                ->where('stage', $stage)
                ->where('idempotency_key', $idempotencyKey)
                ->first();
        }

        if ($existing !== null) {
            return $existing;
        }

        $attempt = (int) (MediaProcessingStage::query()
            ->where('media_id', $mediaId)
            ->where('stage', $stage)
            ->max('attempt') ?? 0) + 1;

        return MediaProcessingStage::query()->create([
            'media_id' => $mediaId,
            'upload_id' => $uploadId,
            'stage' => $stage,
            'state' => ProcessingState::Running,
            'attempt' => $attempt,
            'idempotency_key' => $idempotencyKey,
            'correlation_id' => $correlationId,
            'worker_version' => 'v1',
            'queued_at' => now(),
            'started_at' => now(),
        ]);
    }

    public function succeed(MediaProcessingStage $stage, array $output = []): void
    {
        $stage->update([
            'state' => ProcessingState::Succeeded,
            'progress' => 100,
            'finished_at' => now(),
            'output' => $output,
            'error_category' => null,
            'error_detail' => null,
        ]);
    }

    public function fail(MediaProcessingStage $stage, string $category, string $detail, bool $permanent = false): void
    {
        $stage->update([
            'state' => $permanent ? ProcessingState::PermanentFailed : ProcessingState::RetryableFailed,
            'finished_at' => now(),
            'error_category' => $category,
            'error_detail' => $detail,
        ]);
    }

    public function isSucceeded(string $mediaId, StageEnum $stage): bool
    {
        return MediaProcessingStage::query()
            ->where('media_id', $mediaId)
            ->where('stage', $stage)
            ->where('state', ProcessingState::Succeeded)
            ->exists();
    }
}
