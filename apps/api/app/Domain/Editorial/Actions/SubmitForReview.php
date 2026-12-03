<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Actions;

use App\Domain\Editorial\Services\EditorialStateMachine;
use App\Enums\EditorialState;
use App\Models\MediaSubmission;
use App\Models\User;
use RuntimeException;

final class SubmitForReview
{
    public function __construct(private readonly EditorialStateMachine $machine) {}

    public function execute(User $user, MediaSubmission $submission): MediaSubmission
    {
        if ($submission->owner_id !== $user->getKey()) {
            throw new RuntimeException('Only the uploader may submit this draft.');
        }
        $this->machine->assertTransition($submission->editorial_status, EditorialState::PendingApproval);

        if (! $submission->rights_confirmed) {
            throw new RuntimeException('A rights declaration is required before submission.');
        }
        $confirmed = $submission->metadata_snapshot['user_confirmed'] ?? [];
        if (empty($confirmed['title'])) {
            throw new RuntimeException('A confirmed title is required before submission.');
        }

        $submission->update([
            'editorial_status' => EditorialState::PendingApproval,
            'submitted_at' => now(),
        ]);

        return $submission->fresh();
    }
}
