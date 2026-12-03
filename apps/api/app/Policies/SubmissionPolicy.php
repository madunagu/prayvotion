<?php

declare(strict_types=1);

namespace App\Policies;

use App\Enums\EditorialState;
use App\Models\MediaSubmission;
use App\Models\User;

class SubmissionPolicy
{
    private const OWNER_EDITABLE = [
        EditorialState::Draft,
        EditorialState::AwaitingDetails,
        EditorialState::ReadyForSubmission,
        EditorialState::NeedsRevision,
    ];

    public function view(User $user, MediaSubmission $submission): bool
    {
        return $user->getKey() === $submission->owner_id
            || $user->hasPermissionTo('review.submissions');
    }

    public function update(User $user, MediaSubmission $submission): bool
    {
        return $user->getKey() === $submission->owner_id
            && in_array($submission->editorial_status, self::OWNER_EDITABLE, true);
    }

    public function submit(User $user, MediaSubmission $submission): bool
    {
        return $user->getKey() === $submission->owner_id;
    }

    public function review(User $user, MediaSubmission $submission): bool
    {
        return $user->hasPermissionTo('review.submissions')
            && $user->getKey() !== $submission->owner_id;
    }
}
