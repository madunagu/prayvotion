<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\UploadState;
use App\Models\UploadSession;
use App\Models\User;
use RuntimeException;

final class SignUploadParts
{
    public function __construct(private readonly StorageAdapter $storage) {}

    /** @return array<int, string> part number => signed URL */
    public function execute(User $user, UploadSession $upload, int $fromPart, int $count): array
    {
        if ($upload->owner_id !== $user->getKey()) {
            throw new RuntimeException('This upload does not belong to you.');
        }
        if (! $upload->isActive() || $upload->expires_at->isPast()) {
            throw new RuntimeException('This upload session is no longer active.');
        }

        $batchSize = (int) config('uploads.max_parts_per_batch');
        $count = max(1, min($count, $batchSize));
        $lastPart = min($fromPart + $count - 1, $upload->total_parts);
        $parts = [];

        for ($part = max(1, $fromPart); $part <= $lastPart; $part++) {
            $parts[] = $part;
        }

        $upload->update([
            'state' => UploadState::Uploading,
            'last_activity_at' => now(),
        ]);

        // Dev adapters may not create a real multipart upload but can still issue
        // signed part URLs; production S3 uses the real upload id.
        $uploadId = $upload->multipart_upload_id ?? 'single-upload';

        return $this->storage->presignUploadParts(
            $upload->object_key,
            $uploadId,
            $parts,
            (int) config('uploads.presigned_url_ttl_seconds'),
        );
    }
}
