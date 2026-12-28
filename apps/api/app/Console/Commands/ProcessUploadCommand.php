<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Domain\Media\Actions\ProcessUploadedMedia;
use App\Models\UploadSession;
use Illuminate\Console\Command;

/**
 * Run (or re-run) the full processing pipeline for one completed upload
 * synchronously. Useful for local development without a queue worker and
 * for repairing failed stages (idempotent: succeeded stages are skipped).
 * Jobs on the `media` queue do the same work in production.
 */
final class ProcessUploadCommand extends Command
{
    protected $signature = 'media:process-upload {upload : upload session ULID}';

    protected $description = 'Run the probe/variants/image/transcription/draft pipeline for a completed upload';

    public function handle(ProcessUploadedMedia $pipeline): int
    {
        $upload = UploadSession::query()->find($this->argument('upload'));
        if ($upload === null) {
            $this->error('Upload session not found.');

            return self::FAILURE;
        }

        if ($upload->state->value !== 'completed') {
            $this->error("Upload is not completed (state: {$upload->state->value}).");

            return self::FAILURE;
        }

        $media = $pipeline->execute($upload);
        $this->info("Processed upload into media {$media->getKey()} ({$media->title}).");

        return self::SUCCESS;
    }
}
