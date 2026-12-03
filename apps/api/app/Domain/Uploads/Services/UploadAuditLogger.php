<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Services;

use App\Models\UploadAuditLog;
use Illuminate\Support\Facades\Request;

final class UploadAuditLogger
{
    /** @param array<string, mixed>|null $context */
    public function log(string $uploadId, string $actorId, string $action, ?array $context = null): void
    {
        // Context is restricted to explicit safe fields by callers: never signed
        // URLs, object keys from clients, checksums of private bytes or PII.
        UploadAuditLog::query()->create([
            'upload_id' => $uploadId,
            'actor_id' => $actorId,
            'action' => $action,
            'context' => $context,
            'request_id' => Request::header('X-Request-Id'),
            'created_at' => now()->utc(),
        ]);
    }
}
