<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Enums\AssetType;
use App\Models\Media;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

/** Requeues processing with a NEW package/transcript version, keeping the published version live. */
class ReprocessMedia extends Command
{
    protected $signature = 'media:reprocess {media : media ULID}';

    protected $description = 'Queue reprocessing of a media item without removing the currently published package';

    public function handle(): int
    {
        $media = Media::findOrFail($this->argument('media'));

        $original = $media->mediaAssets()->where('asset_type', AssetType::Original)->firstOrFail();
        $nextVersion = 'v'.((int) $media->mediaAssets()->max('package_version') + 1);
        $correlationId = (string) Str::uuid();

        // In production this dispatches idempotent Probe/FFmpeg/Transcription jobs
        // onto separate queues with resource limits. The currently published assets
        // remain untouched until the replacement package is validated (plan §8.8).
        $media->processingStages()->create([
            'stage' => 'reprocess',
            'state' => 'queued',
            'attempt' => 1,
            'correlation_id' => $correlationId,
            'worker_version' => 'v1',
            'output' => [
                'source_asset_id' => $original->getKey(),
                'target_package_version' => $nextVersion,
            ],
        ]);

        $this->info("Queued reprocessing for {$media->getKey()} as {$nextVersion} (correlation {$correlationId}).");

        return self::SUCCESS;
    }
}
