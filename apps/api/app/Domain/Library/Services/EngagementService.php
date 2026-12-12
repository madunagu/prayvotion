<?php

declare(strict_types=1);

namespace App\Domain\Library\Services;

use App\Enums\PublicationStatus;
use App\Models\ContentLike;
use App\Models\ContentView;
use App\Models\Devotional;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use App\Models\WrittenPost;

/**
 * Unified likes + view counts for media, events, posts and devotionals.
 * Visibility is re-checked server-side against PostgreSQL on every write,
 * so private/unpublished targets return 404 and never leak counts.
 */
final class EngagementService
{
    /** @var list<string> */
    public const TYPES = ['media', 'event', 'post', 'devotional'];

    /** @return array{liked_by_me: bool, like_count: int, view_count: int} */
    public function summary(?User $user, string $type, string $id): array
    {
        return [
            'liked_by_me' => $user !== null && ContentLike::query()
                ->where('user_id', $user->getKey())
                ->where('likeable_type', $type)
                ->where('likeable_id', $id)
                ->exists(),
            'like_count' => ContentLike::query()
                ->where('likeable_type', $type)
                ->where('likeable_id', $id)
                ->count(),
            'view_count' => ContentView::query()
                ->where('viewable_type', $type)
                ->where('viewable_id', $id)
                ->count(),
        ];
    }

    /** @return array{liked_by_me: bool, like_count: int, view_count: int} */
    public function toggleLike(User $user, string $type, string $id): array
    {
        $this->assertPublic($type, $id);

        $existing = ContentLike::query()
            ->where('user_id', $user->getKey())
            ->where('likeable_type', $type)
            ->where('likeable_id', $id)
            ->first();

        if ($existing !== null) {
            $existing->delete();
        } else {
            ContentLike::query()->create([
                'user_id' => $user->getKey(),
                'likeable_type' => $type,
                'likeable_id' => $id,
            ]);
        }

        return $this->summary($user, $type, $id);
    }

    /** @return array{liked_by_me: bool, like_count: int, view_count: int} */
    public function recordView(User $user, string $type, string $id): array
    {
        $this->assertPublic($type, $id);

        ContentView::query()->create([
            'user_id' => $user->getKey(),
            'viewable_type' => $type,
            'viewable_id' => $id,
            'viewed_at' => now(),
        ]);

        return $this->summary($user, $type, $id);
    }

    /** 404 unless the target exists and is publicly visible. */
    public function assertPublic(string $type, string $id): void
    {
        $public = match ($type) {
            'media' => Media::query()->published()->whereKey($id)->exists(),
            'event' => $this->eventIsPublic($id),
            'post' => WrittenPost::query()
                ->whereKey($id)
                ->where('publication_status', PublicationStatus::Published->value)
                ->exists(),
            'devotional' => Devotional::query()
                ->whereKey($id)
                ->where('publication_status', PublicationStatus::Published->value)
                ->exists(),
            default => false,
        };

        abort_unless($public, 404);
    }

    private function eventIsPublic(string $id): bool
    {
        $event = Event::query()->find($id);

        // Mirrors the event detail rule: only current/upcoming events are public.
        return $event !== null
            && ($event->starts_at === null || $event->starts_at >= now());
    }
}
