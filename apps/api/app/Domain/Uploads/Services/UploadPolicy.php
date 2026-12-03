<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Services;

use App\Models\User;
use RuntimeException;

final class UploadPolicy
{
    /** @param array{max_size: int, mime: string, size: int, type: string} $claim */
    public function assertCreationAllowed(User $user, array $claim): void
    {
        if (! $user->isActive()) {
            throw new RuntimeException('The account is not active.');
        }

        if (! in_array($claim['mime'], config('uploads.allowed_mime_types'), true)) {
            throw new RuntimeException('Unsupported media type.');
        }

        if ($claim['size'] <= 0 || $claim['size'] > config('uploads.max_file_size_bytes')) {
            throw new RuntimeException('File size is outside the allowed range.');
        }

        if (! in_array($claim['type'], ['audio', 'video'], true)) {
            throw new RuntimeException('Invalid intended media type.');
        }

        $concurrent = $user->uploadSessions()
            ->whereIn('state', ['created', 'uploading', 'verifying'])
            ->where('expires_at', '>', now())
            ->count();

        if ($concurrent >= config('uploads.max_concurrent_uploads')) {
            throw new RuntimeException('Too many concurrent uploads.');
        }

        $pendingBytes = (int) $user->uploadSessions()
            ->whereIn('state', ['created', 'uploading', 'verifying', 'completed'])
            ->where('expires_at', '>', now())
            ->sum('declared_size');

        if ($pendingBytes + $claim['size'] > config('uploads.max_user_pending_bytes')) {
            throw new RuntimeException('Upload quota exceeded.');
        }
    }
}
