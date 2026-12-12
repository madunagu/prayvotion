<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Models\UploadSession;

/** Returns authoritative server-side multipart state for client reconciliation. */
final class ReconcileUploadState
{
    public function __construct(private readonly StorageAdapter $storage) {}

    public function execute(UploadSession $upload): array
    {
        $completed = $upload->completed_parts ?? [];
        if ($upload->multipart_upload_id !== null) {
            try {
                $stored = $this->storage->listParts($upload->object_key, $upload->multipart_upload_id);
                if ($stored !== []) {
                    $completed = $stored;
                }
            } catch (\Throwable) {
                // Fall back to database-recorded parts.
            }
        }

        return [
            'upload_id' => $upload->getKey(),
            'state' => $upload->state->value,
            'object_key' => $upload->object_key,
            'part_size' => $upload->part_size,
            'total_parts' => $upload->total_parts,
            'completed_parts' => array_map(
                static fn (array $part): array => [
                    'part_number' => $part['part_number'],
                    'etag' => $part['etag'],
                ],
                $completed,
            ),
            'expires_at' => $upload->expires_at->toISOString(),
        ];
    }
}
