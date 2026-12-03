<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Services;

use App\Enums\EditorialState;
use RuntimeException;

/** Explicit editorial transitions; technical processing state is tracked separately. */
final class EditorialStateMachine
{
    private const TRANSITIONS = [
        EditorialState::Draft->value => [EditorialState::AwaitingDetails, EditorialState::ReadyForSubmission, EditorialState::Withdrawn],
        EditorialState::AwaitingDetails->value => [EditorialState::ReadyForSubmission, EditorialState::Withdrawn],
        EditorialState::ReadyForSubmission->value => [EditorialState::PendingApproval, EditorialState::Draft, EditorialState::Withdrawn],
        EditorialState::PendingApproval->value => [EditorialState::Approved, EditorialState::Rejected, EditorialState::NeedsRevision, EditorialState::Withdrawn],
        EditorialState::NeedsRevision->value => [EditorialState::ReadyForSubmission, EditorialState::Rejected],
        EditorialState::Approved->value => [],
        EditorialState::Rejected->value => [],
        EditorialState::Withdrawn->value => [],
    ];

    public function canTransition(EditorialState $from, EditorialState $to): bool
    {
        return in_array($to, self::TRANSITIONS[$from->value], true);
    }

    public function assertTransition(EditorialState $from, EditorialState $to): void
    {
        if (! $this->canTransition($from, $to)) {
            throw new RuntimeException("Invalid editorial transition: {$from->value} -> {$to->value}");
        }
    }
}
