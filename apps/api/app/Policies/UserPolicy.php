<?php

declare(strict_types=1);

namespace App\Policies;

use App\Domain\Identity\Services\SuperAdminGuard;
use App\Enums\Permission;
use App\Models\User;

class UserPolicy
{
    public function __construct(private readonly SuperAdminGuard $guard) {}

    public function viewAny(User $user): bool
    {
        return $user->hasPermissionTo(Permission::ManageUsers->value);
    }

    public function view(User $user, User $target): bool
    {
        return $user->is($target) || $user->hasPermissionTo(Permission::ManageUsers->value);
    }

    public function update(User $user, User $target): bool
    {
        return $user->is($target) || $user->hasPermissionTo(Permission::ManageUsers->value);
    }

    public function delete(User $user, User $target): bool
    {
        if (! $user->hasPermissionTo(Permission::ManageUsers->value) || $user->is($target)) {
            return false;
        }

        return ! $this->guard->isLastActive($target);
    }
}
