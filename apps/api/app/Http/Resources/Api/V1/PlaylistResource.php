<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Models\Media;
use App\Models\Playlist;
use App\Models\PlaylistItem;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Playlist */
class PlaylistResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->getKey(),
            'title' => $this->title,
            'description' => $this->description,
            'visibility' => $this->visibility,
            'items' => $this->whenLoaded('items', function (): array {
                /** @var Collection<int, PlaylistItem> $items */
                $items = $this->items;

                $mediaIds = $items->pluck('media_id');
                /** @var \Illuminate\Support\Collection<string, Media> $media */
                $media = Media::query()
                    ->whereIn('id', $mediaIds)
                    ->get()
                    ->keyBy(fn (Media $track): string => (string) $track->getKey());

                return $items->map(function (PlaylistItem $item) use ($media): array {
                    $track = $media->get((string) $item->media_id);

                    return [
                        'id' => $item->getKey(),
                        'media_id' => $item->media_id,
                        'position' => $item->position,
                        'title' => $track?->title,
                        'media_type' => $track?->media_type,
                        'duration_ms' => $track?->duration_ms,
                        'artists' => $track?->artists()->pluck('name')->values()->all() ?? [],
                    ];
                })->values()->all();
            }),
        ];
    }
}
