<?php

declare(strict_types=1);

namespace Tests\Unit\Editorial;

use App\Domain\Editorial\Services\EditorialStateMachine;
use App\Enums\EditorialState;
use RuntimeException;
use Tests\TestCase;

class EditorialStateMachineTest extends TestCase
{
    public function test_full_happy_path(): void
    {
        $machine = new EditorialStateMachine;
        $path = [
            EditorialState::Draft,
            EditorialState::ReadyForSubmission,
            EditorialState::PendingApproval,
            EditorialState::Approved,
        ];

        for ($i = 0; $i < count($path) - 1; $i++) {
            $this->assertTrue($machine->canTransition($path[$i], $path[$i + 1]));
        }
    }

    public function test_revision_path(): void
    {
        $machine = new EditorialStateMachine;

        $this->assertTrue($machine->canTransition(EditorialState::PendingApproval, EditorialState::NeedsRevision));
        $this->assertTrue($machine->canTransition(EditorialState::NeedsRevision, EditorialState::ReadyForSubmission));
        $this->assertTrue($machine->canTransition(EditorialState::ReadyForSubmission, EditorialState::PendingApproval));
    }

    public function test_client_cannot_skip_to_approved(): void
    {
        $machine = new EditorialStateMachine;

        $this->assertFalse($machine->canTransition(EditorialState::Draft, EditorialState::Approved));
        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('Invalid editorial transition');
        $machine->assertTransition(EditorialState::Draft, EditorialState::Approved);
    }

    public function test_terminal_states_are_final(): void
    {
        $machine = new EditorialStateMachine;

        foreach ([EditorialState::Approved, EditorialState::Rejected, EditorialState::Withdrawn] as $terminal) {
            foreach (EditorialState::cases() as $target) {
                $this->assertFalse($machine->canTransition($terminal, $target));
            }
        }
    }
}
