<?php

declare(strict_types=1);

namespace App\Domain\Library\Services;

use App\Models\ContentLike;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Media;
use App\Models\PlaybackHistory;
use App\Models\User;
use RuntimeException;

final class LibraryService
{
    /** Milestone-based: coalesce rapid updates to the same media (plan §7.6). */
    private const HISTORY_COALESCE_SECONDS = 30;

    public function like(User $user, string $mediaId): void
    {
        Media::findOrFail($mediaId);
        Like::query()->firstOrCreate(['user_id' => $user->getKey(), 'media_id' => $mediaId]);
        // Keep the polymorphic engagement counts in sync with library likes.
        ContentLike::query()->firstOrCreate([
            'user_id' => $user->getKey(),
            'likeable_type' => 'media',
            'likeable_id' => $mediaId,
        ]);
    }

    public function unlike(User $user, string $mediaId): void
    {
        Like::query()->where('user_id', $user->getKey())->where('media_id', $mediaId)->delete();
        ContentLike::query()
            ->where('user_id', $user->getKey())
            ->where('likeable_type', 'media')
            ->where('likeable_id', $mediaId)
            ->delete();
    }

    public function follow(User $user, string $type, string $entityId): void
    {
        if (! in_array($type, ['artists', 'organisations', 'events', 'users'], true)) {
            throw new RuntimeException('Unsupported follow target.');
        }
        Follow::query()->firstOrCreate([
            'user_id' => $user->getKey(),
            'followable_type' => $type,
            'followable_id' => $entityId,
        ]);
    }

    public function unfollow(User $user, string $type, string $entityId): void
    {
        Follow::query()
            ->where('user_id', $user->getKey())
            ->where('followable_type', $type)
            ->where('followable_id', $entityId)
            ->delete();
    }

    /** Records a playback milestone, not every tick. Privacy: history is clearable. */
    public function recordPlay(User $user, string $mediaId, int $positionMs, bool $completed, ?string $source = null): PlaybackHistory
    {
        Media::findOrFail($mediaId);
        $recent = PlaybackHistory::query()
            ->where('user_id', $user->getKey())
            ->where('media_id', $mediaId)
            ->where('played_at', '>=', now()->subSeconds(self::HISTORY_COALESCE_SECONDS))
            ->latest('played_at')
            ->first();

        if ($recent !== null && ! $completed) {
            $recent->update(['position_ms' => $positionMs, 'played_at' => now()]);

            return $recent;
        }

        return PlaybackHistory::query()->create([
            'user_id' => $user->getKey(),
            'media_id' => $mediaId,
            'played_at' => now(),
            'position_ms' => $positionMs,
            'completed' => $completed,
            'source' => $source,
        ]);
    }

    public function clearHistory(User $user): int
    {
        return PlaybackHistory::query()->where('user_id', $user->getKey())->delete();
    }
}
