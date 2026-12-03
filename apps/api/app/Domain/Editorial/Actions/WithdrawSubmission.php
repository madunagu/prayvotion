<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Actions;

use App\Domain\Editorial\Services\EditorialStateMachine;
use App\Enums\EditorialState;
use App\Models\MediaSubmission;
use App\Models\User;
use RuntimeException;

final class WithdrawSubmission
{
    public function __construct(private readonly EditorialStateMachine $machine) {}

    public function execute(User $user, MediaSubmission $submission): MediaSubmission
    {
        if ($submission->owner_id !== $user->getKey()) {
            throw new RuntimeException('Only the uploader may withdraw this submission.');
        }
        $this->machine->assertTransition($submission->editorial_status, EditorialState::Withdrawn);

        $submission->update(['editorial_status' => EditorialState::Withdrawn]);

        return $submission->fresh();
    }
}
