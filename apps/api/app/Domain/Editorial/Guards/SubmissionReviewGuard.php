<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Guards;

use App\Enums\Permission;
use App\Models\User;
use RuntimeException;

/**
 * Editorial invariant: a reviewer must hold the approve permission and must never
 * be the uploader of the submission. Wired to endpoints in Phase 6; the rule itself
 * is enforced here (server-side) and tested now.
 */
final class SubmissionReviewGuard
{
    public function canReview(User $reviewer, string $ownerId): bool
    {
        return $reviewer->hasPermissionTo(Permission::ApproveSubmissions->value)
            && $reviewer->getKey() !== $ownerId;
    }

    public function ensureCanReview(User $reviewer, string $ownerId): void
    {
        if ($reviewer->getKey() === $ownerId) {
            throw new RuntimeException('An administrator cannot review their own submission.');
        }

        if (! $reviewer->hasPermissionTo(Permission::ApproveSubmissions->value)) {
            throw new RuntimeException('The user is not permitted to approve submissions.');
        }
    }
}
