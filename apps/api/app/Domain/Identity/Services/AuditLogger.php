<?php

declare(strict_types=1);

namespace App\Domain\Identity\Services;

use App\Models\AdminAuditLog;
use App\Models\User;
use Illuminate\Support\Facades\Request;

final class AuditLogger
{
    /**
     * Record a privileged action. Only accepts explicit, non-sensitive fields —
     * never raw request bodies, tokens, signed URLs or private object keys.
     *
     * @param  array<string, mixed>|null  $before
     * @param  array<string, mixed>|null  $after
     */
    public function log(
        User $actor,
        string $action,
        ?string $targetType = null,
        ?string $targetId = null,
        ?array $before = null,
        ?array $after = null,
        ?string $reason = null,
    ): AdminAuditLog {
        return AdminAuditLog::query()->create([
            'actor_id' => $actor->getKey(),
            'action' => $action,
            'target_type' => $targetType,
            'target_id' => $targetId,
            'before' => $before,
            'after' => $after,
            'reason' => $reason,
            'request_id' => Request::header('X-Request-Id'),
            'created_at' => now()->utc(),
        ]);
    }
}
