<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Domain\Discovery\Services\ContentPresentationService;
use App\Domain\Library\Services\EngagementService;
use App\Models\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Media */
class MediaResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->getKey(),
            'title' => $this->title,
            'description' => $this->description,
            'media_type' => $this->media_type,
            'duration_ms' => $this->duration_ms,
            'primary_language' => $this->primary_language,
            'publication_status' => $this->publication_status->value,
            'is_public' => $this->isPublic(),
            'owner_id' => $this->owner_id,
            'published_at' => $this->published_at?->toISOString(),
            ...app(EngagementService::class)->summary($request->user(), 'media', (string) $this->getKey()),
            'preview_gif_url' => app(ContentPresentationService::class)->mediaPreviewGifUrl($this->resource),
            'thumbnail_url' => app(ContentPresentationService::class)->mediaThumbnailUrl($this->resource),
            'artist_names' => $this->whenLoaded('artists', fn () => $this->artists->pluck('name')->values()->all()),
            'artists' => $this->whenLoaded('artists', fn () => $this->artists->map(function ($artist): array {
                $pivot = $artist->getAttribute('pivot');

                return [
                    'id' => $artist->getKey(),
                    'name' => $artist->getAttribute('name'),
                    'role' => $pivot?->getAttribute('contribution_role'),
                    'role_label' => $pivot?->getAttribute('role_label'),
                    'display_order' => (int) ($pivot?->getAttribute('display_order') ?? 0),
                ];
            })->sortBy('display_order')->values()->all()),
            'events' => $this->whenLoaded('events', fn () => $this->events->pluck('name')->values()->all()),
            'organisations' => $this->whenLoaded('organisations', fn () => $this->organisations->pluck('name')->values()->all()),
            'genres' => $this->whenLoaded('genres', fn () => $this->genres->pluck('name')->values()->all()),
        ];
    }
}
