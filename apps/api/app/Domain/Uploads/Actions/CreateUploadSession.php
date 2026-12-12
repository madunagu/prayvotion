<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Actions;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Domain\Uploads\Services\UploadAuditLogger;
use App\Domain\Uploads\Services\UploadPolicy;
use App\Enums\UploadState;
use App\Models\UploadSession;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

final class CreateUploadSession
{
    public function __construct(
        private readonly StorageAdapter $storage,
        private readonly UploadPolicy $policy,
        private readonly UploadAuditLogger $audit,
    ) {}

    /** @param array<string, mixed> $claim */
    public function execute(User $user, array $claim): UploadSession
    {
        $this->policy->assertCreationAllowed($user, $claim);

        $partSize = (int) config('uploads.part_size_bytes');
        $totalParts = max(1, (int) ceil($claim['size'] / $partSize));
        $state = (string) config('uploads.storage_adapter');
        $objectKey = $this->generateObjectKey($claim['original_filename']);

        return DB::transaction(function () use ($user, $claim, $partSize, $totalParts, $state, $objectKey): UploadSession {
            // Idempotency: replaying the same key for the same owner returns the
            // original session and never creates a second object/multipart upload.
            $existing = UploadSession::query()
                ->where('owner_id', $user->getKey())
                ->where('idempotency_key', $claim['idempotency_key'])
                ->first();

            if ($existing !== null) {
                return $existing;
            }

            $upload = new UploadSession;
            $upload->owner_id = $user->getKey();
            $upload->idempotency_key = $claim['idempotency_key'];
            $upload->intended_media_type = $claim['type'];
            $upload->original_filename = $claim['original_filename'];
            $upload->declared_mime_type = $claim['mime'];
            $upload->declared_size = $claim['size'];
            $upload->expected_checksum = $claim['checksum'] ?? null;
            $upload->checksum_algorithm = isset($claim['checksum']) ? 'sha256' : null;
            $upload->storage_disk = $state;
            $upload->object_key = $objectKey;
            $upload->part_size = $partSize;
            $upload->total_parts = $totalParts;
            $upload->state = UploadState::Created;
            $upload->expires_at = now()->addMinutes((int) config('uploads.session_ttl_minutes'));
            $upload->last_activity_at = now();

            if (in_array($state, ['s3', 'local'], true)) {
                $upload->multipart_upload_id = $this->storage->createMultipartUpload(
                    $objectKey,
                    $claim['mime'],
                );
            }

            $upload->save();
            $this->audit->log($upload->getKey(), $user->getKey(), 'upload.session_created', [
                'media_type' => $claim['type'],
                'declared_size' => $claim['size'],
            ]);

            return $upload;
        });
    }

    /** Opaque key: random ULID + sanitised extension; never the user filename. */
    private function generateObjectKey(string $filename): string
    {
        $extension = strtolower((string) pathinfo($filename, PATHINFO_EXTENSION));
        $extension = preg_replace('/[^a-z0-9]/', '', $extension) ?: 'bin';
        $prefix = (string) config('uploads.private_disk');

        return "{$prefix}/originals/".strtolower((string) Str::ulid()).".{$extension}";
    }
}
