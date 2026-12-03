<?php

declare(strict_types=1);

namespace App\Policies;

use App\Enums\Permission;
use App\Models\Media;
use App\Models\User;

class MediaPolicy
{
    public function view(?User $user, Media $media): bool
    {
        // Public endpoints never expose pending/private media (plan §6.2, §9.4).
        if ($media->isPublic()) {
            return true;
        }

        return $user !== null
            && ($user->getKey() === $media->owner_id
                || $user->hasPermissionTo(Permission::ManageCatalogue->value)
                || $user->hasPermissionTo(Permission::ReviewSubmissions->value));
    }

    public function update(User $user, Media $media): bool
    {
        return $user->getKey() === $media->owner_id
            || $user->hasPermissionTo(Permission::ManageCatalogue->value);
    }
}
