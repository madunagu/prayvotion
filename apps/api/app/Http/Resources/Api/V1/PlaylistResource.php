<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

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

                return $items->map(fn ($item): array => [
                    'id' => $item->getKey(),
                    'media_id' => $item->media_id,
                    'position' => $item->position,
                ])->values()->all();
            }),
        ];
    }
}
