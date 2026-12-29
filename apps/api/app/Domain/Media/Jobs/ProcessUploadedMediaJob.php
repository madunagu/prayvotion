<?php

declare(strict_types=1);

namespace App\Domain\Media\Jobs;

use App\Domain\Media\Actions\ProcessUploadedMedia;
use App\Models\UploadSession;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Async processing for a completed upload. Idempotent: the orchestrator
 * skips succeeded stages, so retries are safe. On the `sync` queue (tests /
 * local dev without Redis) it runs inline during complete().
 */
final class ProcessUploadedMediaJob implements ShouldQueue
{
    use Dispatchable;
    use InteractsWithQueue;
    use Queueable;
    use SerializesModels;

    public int $tries = 3;

    /** @var list<int> */
    public array $backoff = [30, 120, 300];

    public function __construct(private readonly string $uploadId) {}

    public function handle(ProcessUploadedMedia $pipeline): void
    {
        $upload = UploadSession::query()->findOrFail($this->uploadId);

        try {
            $pipeline->execute($upload);
        } catch (Throwable $exception) {
            // Stage failures are recorded durably (probe permanent, others
            // retryable) and surfaced in the cascade; never fail the already-
            // completed upload response. Retry via POST /uploads/{id}/process
            // or `php artisan media:process-upload {id}` resumes idempotently.
            Log::error('ProcessUploadedMediaJob failed; stages recorded for retry.', [
                'upload_id' => $this->uploadId,
                'error' => $exception->getMessage(),
            ]);
        }
    }
}
