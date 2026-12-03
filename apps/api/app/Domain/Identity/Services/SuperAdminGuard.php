<?php

declare(strict_types=1);

namespace App\Domain\Identity\Services;

use App\Enums\Role;
use App\Models\User;
use RuntimeException;

final class SuperAdminGuard
{
    public function countActive(): int
    {
        return User::query()
            ->where('is_active', true)
            ->whereHas('roles', fn ($query) => $query->where('name', Role::SuperAdmin->value))
            ->count();
    }

    public function isLastActive(User $user): bool
    {
        return $user->isActive()
            && $user->hasRole(Role::SuperAdmin->value)
            && $this->countActive() <= 1;
    }

    public function assertNotLastActive(User $user): void
    {
        if ($this->isLastActive($user)) {
            throw new RuntimeException('The final active Super Admin cannot be removed or demoted.');
        }
    }
}
