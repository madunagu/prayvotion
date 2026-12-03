<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\UploadState;
use App\Models\UploadSession;

/** Scheduled cleanup: aborts expired multipart uploads, never touches completed originals. */
final class ExpireStaleUploads
{
    public function __construct(private readonly StorageAdapter $storage) {}

    /** @return int number of expired sessions */
    public function execute(): int
    {
        $stale = UploadSession::query()
            ->whereIn('state', [UploadState::Created, UploadState::Uploading, UploadState::Verifying])
            ->where('expires_at', '<', now())
            ->get();

        foreach ($stale as $upload) {
            if ($upload->multipart_upload_id !== null) {
                $this->storage->abortMultipartUpload(
                    $upload->object_key,
                    $upload->multipart_upload_id,
                    array_column($upload->completed_parts ?? [], 'part_number'),
                );
            }
            $upload->update(['state' => UploadState::Expired]);
        }

        return $stale->count();
    }
}
