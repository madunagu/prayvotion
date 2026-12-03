<?php

declare(strict_types=1);

namespace App\Domain\Identity\Actions;

use App\Domain\Identity\Services\AuditLogger;
use App\Domain\Identity\Services\SuperAdminGuard;
use App\Enums\Role;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use RuntimeException;

final class ManageRole
{
    public function __construct(
        private readonly AuditLogger $audit,
        private readonly SuperAdminGuard $guard,
    ) {}

    public function assign(User $actor, User $target, Role $role): void
    {
        $this->assertPrivileged($actor);
        $this->assertPrivilegedRole($role);
        $this->assertActive($actor);
        $this->assertActive($target);

        DB::transaction(function () use ($actor, $target, $role): void {
            $target->assignRole($role->value);
            $this->audit->log(
                actor: $actor,
                action: 'role.assigned',
                targetType: User::class,
                targetId: $target->getKey(),
                after: ['role' => $role->value],
            );
        });
    }

    public function revoke(User $actor, User $target, Role $role): void
    {
        $this->assertPrivileged($actor);
        $this->assertPrivilegedRole($role);
        $this->assertActive($actor);

        DB::transaction(function () use ($actor, $target, $role): void {
            if ($role === Role::SuperAdmin && $target->hasRole($role->value)) {
                $this->guard->assertNotLastActive($target);
            }

            $before = $target->getRoleNames()->all();
            $target->removeRole($role->value);

            $this->audit->log(
                actor: $actor,
                action: 'role.revoked',
                targetType: User::class,
                targetId: $target->getKey(),
                before: ['roles' => $before],
                after: ['roles' => $target->getRoleNames()->all()],
            );
        });
    }

    public function deactivate(User $actor, User $target): void
    {
        $this->assertPrivileged($actor);
        $this->assertActive($actor);

        DB::transaction(function () use ($actor, $target): void {
            $this->guard->assertNotLastActive($target);

            $wasActive = $target->isActive();
            $target->is_active = false;
            $target->save();

            $this->audit->log(
                actor: $actor,
                action: 'user.deactivated',
                targetType: User::class,
                targetId: $target->getKey(),
                before: ['is_active' => $wasActive],
                after: ['is_active' => false],
            );
        });
    }

    private function assertPrivileged(User $actor): void
    {
        if (! $actor->canAssignRoles()) {
            throw new RuntimeException('Only a Super Admin may grant or revoke administrative roles.');
        }
    }

    private function assertPrivilegedRole(Role $role): void
    {
        if (! in_array($role, Role::privileged(), true)) {
            throw new RuntimeException('This endpoint only manages administrative roles.');
        }
    }

    private function assertActive(User $user): void
    {
        if (! $user->isActive()) {
            throw new RuntimeException('The account is not active.');
        }
    }
}
