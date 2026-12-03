<?php

declare(strict_types=1);

namespace App\Domain\Library\Services;

use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\Playlist;
use App\Models\PlaylistItem;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use RuntimeException;

final class PlaylistService
{
    public function create(User $user, string $title, ?string $description = null): Playlist
    {
        return Playlist::query()->create([
            'user_id' => $user->getKey(),
            'title' => $title,
            'description' => $description,
        ]);
    }

    public function update(User $user, Playlist $playlist, array $attributes): Playlist
    {
        $this->assertOwner($user, $playlist);
        $playlist->update(array_intersect_key($attributes, array_flip(['title', 'description', 'visibility'])));

        return $playlist->fresh();
    }

    public function delete(User $user, Playlist $playlist): void
    {
        $this->assertOwner($user, $playlist);
        $playlist->delete();
    }

    public function addItem(User $user, Playlist $playlist, string $mediaId): PlaylistItem
    {
        $this->assertOwner($user, $playlist);
        $media = Media::findOrFail($mediaId);
        if ($media->publication_status !== PublicationStatus::Published && $media->owner_id !== $user->getKey()) {
            throw new RuntimeException('This media is not available.');
        }

        return DB::transaction(function () use ($playlist, $media, $user): PlaylistItem {
            $existing = PlaylistItem::query()->where('playlist_id', $playlist->getKey())->where('media_id', $media->getKey())->first();
            if ($existing !== null) {
                return $existing;
            }

            $position = (int) (PlaylistItem::query()->where('playlist_id', $playlist->getKey())->max('position') ?? 0) + 1;

            return PlaylistItem::query()->create([
                'playlist_id' => $playlist->getKey(),
                'media_id' => $media->getKey(),
                'position' => $position,
                'added_by' => $user->getKey(),
            ]);
        });
    }

    public function removeItem(User $user, Playlist $playlist, string $itemId): void
    {
        $this->assertOwner($user, $playlist);
        PlaylistItem::query()->where('playlist_id', $playlist->getKey())->whereKey($itemId)->delete();
        $this->compact($playlist);
    }

    /** Atomically applies an explicit ordered list of item IDs (reorder). */
    public function reorder(User $user, Playlist $playlist, array $itemIds): void
    {
        $this->assertOwner($user, $playlist);

        $existing = PlaylistItem::query()->where('playlist_id', $playlist->getKey())->pluck('id')->all();
        sort($existing);
        $submitted = array_values(array_unique($itemIds));
        sort($submitted);
        if ($existing !== $submitted) {
            throw new RuntimeException('The item list does not match the playlist.');
        }

        DB::transaction(function () use ($playlist, $itemIds): void {
            foreach (array_values($itemIds) as $index => $itemId) {
                PlaylistItem::query()
                    ->where('playlist_id', $playlist->getKey())
                    ->whereKey($itemId)
                    ->update(['position' => $index + 1]);
            }
        });
    }

    private function compact(Playlist $playlist): void
    {
        $items = PlaylistItem::query()->where('playlist_id', $playlist->getKey())->orderBy('position')->get();
        foreach ($items as $index => $item) {
            $item->update(['position' => $index + 1]);
        }
    }

    private function assertOwner(User $user, Playlist $playlist): void
    {
        if ($playlist->user_id !== $user->getKey()) {
            throw new RuntimeException('Only the playlist owner may change it.');
        }
    }
}
