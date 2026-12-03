<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Models\UploadSession;

/** Returns authoritative server-side multipart state for client reconciliation. */
final class ReconcileUploadState
{
    public function execute(UploadSession $upload): array
    {
        $completed = $upload->completed_parts ?? [];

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
