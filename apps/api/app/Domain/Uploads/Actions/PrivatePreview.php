<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Models\UploadSession;
use App\Models\User;
use RuntimeException;

/** Short-lived, private preview for the uploader or an authorised reviewer. */
final class PrivatePreview
{
    public function __construct(private readonly StorageAdapter $storage) {}

    public function execute(User $user, UploadSession $upload, bool $isReviewer): string
    {
        $isOwner = $upload->owner_id === $user->getKey();
        if (! $isOwner && ! $isReviewer) {
            throw new RuntimeException('You may not preview this upload.');
        }

        if ($upload->verified_object_key === null) {
            throw new RuntimeException('No verified object is available for preview.');
        }

        return $this->storage->presignDownload(
            $upload->verified_object_key,
            (int) config('uploads.presigned_url_ttl_seconds'),
        );
    }
}
