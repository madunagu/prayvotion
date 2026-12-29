<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Media\Jobs\ProcessUploadedMediaJob;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Domain\Uploads\Services\UploadAuditLogger;
use App\Enums\UploadState;
use App\Models\UploadSession;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use RuntimeException;

final class CompleteUpload
{
    public function __construct(
        private readonly StorageAdapter $storage,
        private readonly UploadAuditLogger $audit,
    ) {}

    /**
     * Idempotent. Completes the multipart upload, verifies object size and checksum,
     * and records a trusted original. Client-declared size/checksum are hints only.
     *
     * @param  list<array{part_number: int, etag: string}>  $parts
     */
    public function execute(User $user, UploadSession $upload, array $parts): UploadSession
    {
        if ($upload->owner_id !== $user->getKey()) {
            throw new RuntimeException('This upload does not belong to you.');
        }

        if ($upload->state === UploadState::Completed) {
            return $upload;
        }

        if (! $upload->isActive() || $upload->expires_at->isPast()) {
            throw new RuntimeException('This upload session is no longer active.');
        }

        $this->validateParts($upload, $parts);

        try {
            $session = DB::transaction(function () use ($upload, $parts, $user): UploadSession {
                $fresh = UploadSession::query()->whereKey($upload->getKey())->lockForUpdate()->firstOrFail();
                if ($fresh->state === UploadState::Completed) {
                    return $fresh;
                }

                $fresh->update(['state' => UploadState::Verifying]);

                if ($fresh->multipart_upload_id !== null) {
                    $this->storage->completeMultipartUpload($fresh->object_key, $fresh->multipart_upload_id, $parts);
                }

                $head = $this->storage->headObject($fresh->object_key);

                if ($head['size'] !== $fresh->declared_size) {
                    throw new RuntimeException('size_mismatch');
                }

                if ($fresh->expected_checksum !== null && $head['checksum'] !== null
                    && ! hash_equals($fresh->expected_checksum, (string) $head['checksum'])) {
                    throw new RuntimeException('checksum_mismatch');
                }

                $fresh->update([
                    'state' => UploadState::Completed,
                    'completed_parts' => $parts,
                    'completed_at' => now(),
                    'verified_object_key' => $fresh->object_key,
                ]);

                $this->audit->log($fresh->getKey(), $user->getKey(), 'upload.completed', [
                    'verified_size' => $head['size'],
                ]);

                // Async pipeline: probe -> variants/images -> transcription ->
                // editable draft. Idempotent; safe on the sync queue too.
                ProcessUploadedMediaJob::dispatch($fresh->getKey())->afterCommit();

                return $fresh;
            });
        } catch (RuntimeException $exception) {
            // Persist a failed state outside the rolled-back transaction so the
            // uploader sees an actionable failure instead of a stuck session.
            $code = in_array($exception->getMessage(), ['size_mismatch', 'checksum_mismatch'], true)
                ? $exception->getMessage()
                : 'completion_failed';

            $upload->update([
                'state' => UploadState::Failed,
                'failure_code' => $code,
                'failure_message' => 'Verification failed; please retry or re-upload.',
            ]);

            throw new RuntimeException($code === 'size_mismatch'
                ? 'Size verification failed.'
                : 'Checksum verification failed.');
        }

        return $session;
    }

    /** @param list<array{part_number: int, etag: string}> $parts */
    private function validateParts(UploadSession $upload, array $parts): void
    {
        if (count($parts) !== $upload->total_parts) {
            throw new RuntimeException('The submitted part list is incomplete.');
        }

        $seen = [];
        foreach ($parts as $part) {
            $number = (int) $part['part_number'];
            if ($number < 1 || $number > $upload->total_parts || isset($seen[$number])) {
                throw new RuntimeException('Invalid or duplicate part number.');
            }
            if (empty($part['etag'])) {
                throw new RuntimeException('A part is missing its ETag.');
            }
            $seen[$number] = true;
        }
    }
}
