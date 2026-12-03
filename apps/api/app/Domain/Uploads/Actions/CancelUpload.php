<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Domain\Uploads\Services\UploadAuditLogger;
use App\Enums\UploadState;
use App\Models\UploadSession;
use App\Models\User;
use RuntimeException;

final class CancelUpload
{
    public function __construct(
        private readonly StorageAdapter $storage,
        private readonly UploadAuditLogger $audit,
    ) {}

    public function execute(User $user, UploadSession $upload): UploadSession
    {
        if ($upload->owner_id !== $user->getKey()) {
            throw new RuntimeException('This upload does not belong to you.');
        }
        if ($upload->state === UploadState::Completed) {
            throw new RuntimeException('A completed upload cannot be cancelled.');
        }

        $parts = array_column($upload->completed_parts ?? [], 'part_number');
        if ($upload->multipart_upload_id !== null) {
            $this->storage->abortMultipartUpload($upload->object_key, $upload->multipart_upload_id, $parts);
        }

        $upload->update(['state' => UploadState::Cancelled]);
        $this->audit->log($upload->getKey(), $user->getKey(), 'upload.cancelled');

        return $upload;
    }
}
