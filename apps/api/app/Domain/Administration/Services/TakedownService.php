<?php

declare(strict_types=1);

namespace App\Domain\Administration\Services;

use App\Domain\Identity\Services\AuditLogger;
use App\Domain\Search\Services\SearchIndexer;
use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\SearchIndexOutbox;
use App\Models\User;
use Illuminate\Support\Facades\DB;

/** Removes media from public API, search and playback in one transaction. */
final class TakedownService
{
    public function __construct(
        private readonly AuditLogger $audit,
        private readonly SearchIndexer $indexer,
    ) {}

    public function takedownMedia(User $admin, Media $media, string $reason): Media
    {
        $media = DB::transaction(function () use ($admin, $media, $reason): Media {
            $media->update(['publication_status' => PublicationStatus::Unpublished]);

            // Atomic with state change; consumer removes all public search documents.
            SearchIndexOutbox::query()->create([
                'event_type' => 'media.unpublished',
                'aggregate_type' => 'media',
                'aggregate_id' => $media->getKey(),
                'payload' => ['media_id' => $media->getKey()],
                'status' => 'pending',
                'available_at' => now(),
            ]);

            $this->audit->log($admin, 'media.takedown', Media::class, $media->getKey(), after: ['reason' => $reason]);

            return $media->fresh();
        });

        // Also apply removal synchronously where possible; a retryable outbox event
        // guarantees eventual removal even if the index backend is unavailable.
        $this->indexer->removeMedia($media->getKey());

        return $media;
    }
}
