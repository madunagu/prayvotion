<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\Playlist;
use App\Models\User;

class PlaylistPolicy
{
    public function view(User $user, Playlist $playlist): bool
    {
        return $playlist->user_id === $user->getKey() || $playlist->visibility === 'public';
    }

    public function update(User $user, Playlist $playlist): bool
    {
        return $playlist->user_id === $user->getKey();
    }

    public function delete(User $user, Playlist $playlist): bool
    {
        return $playlist->user_id === $user->getKey();
    }
}
