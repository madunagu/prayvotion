<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Discovery\Services\ContentPresentationService;
use App\Http\Controllers\Controller;
use App\Models\Artist;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Relations\Pivot;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Canonical minister (person) profile: everything linked to one Artist —
 * featured-at events, songs/videos (with track role + order), and church
 * teams (organisation, role, order). Public read; unpublished media is
 * never exposed (owner/reviewer see all via MediaPolicy in list building —
 * here we only return published rows to keep the public contract simple and
 * leak-proof).
 */
final class MinisterProfileController extends Controller
{
    public function __construct(private readonly ContentPresentationService $presentation) {}

    public function __invoke(Request $request, Artist $artist): JsonResponse
    {
        $artist->load('aliases');

        $media = $artist->media()
            ->with(['artists', 'organisations'])
            ->orderByPivot('display_order')
            ->latest('published_at')
            ->get()
            ->filter(fn ($item): bool => $item->isPublic())
            ->values();

        $events = $artist->events()
            ->with(['venue', 'organisations'])
            ->orderByPivot('display_order')
            ->orderBy('starts_at')
            ->get();

        $organisations = $artist->organisations()
            ->orderByPivot('display_order')
            ->get();

        return response()->json(['data' => [
            'id' => $artist->getKey(),
            'name' => $artist->name,
            'description' => $artist->description,
            'aliases' => $artist->aliases->pluck('alias')->values()->all(),
            'counts' => [
                'media' => $media->count(),
                'events_featured' => $events->count(),
                'church_teams' => $organisations->count(),
            ],
            'media' => $media->map(function ($item): array {
                $pivot = $item->getAttribute('pivot');
                $role = $pivot instanceof Pivot ? $pivot->getAttribute('contribution_role') : null;
                $roleLabel = $pivot instanceof Pivot ? $pivot->getAttribute('role_label') : null;
                $order = $pivot instanceof Pivot ? (int) ($pivot->getAttribute('display_order') ?? 0) : 0;

                return [
                    'id' => $item->getKey(),
                    'title' => $item->title,
                    'description' => $item->description,
                    'media_type' => $item->media_type,
                    'duration_ms' => $item->duration_ms,
                    'published_at' => $item->published_at?->toISOString(),
                    'role' => $role,
                    'role_label' => $roleLabel,
                    'display_order' => $order,
                    'preview_gif_url' => $this->presentation->mediaPreviewGifUrl($item),
                    'thumbnail_url' => $this->presentation->mediaThumbnailUrl($item),
                    'artists' => $this->peopleOf($item->artists),
                    'organisations' => $item->organisations->map(fn ($org): array => [
                        'id' => $org->getKey(),
                        'name' => $org->getAttribute('name'),
                    ])->values()->all(),
                ];
            })->values()->all(),
            'events' => $events->map(function ($event): array {
                $pivot = $event->getAttribute('pivot');
                $role = $pivot instanceof Pivot ? $pivot->getAttribute('role') : null;
                $roleLabel = $pivot instanceof Pivot ? $pivot->getAttribute('role_label') : null;
                $order = $pivot instanceof Pivot ? (int) ($pivot->getAttribute('display_order') ?? 0) : 0;
                /** @var mixed $venue */
                $venue = $event->venue;

                return [
                    'id' => $event->getKey(),
                    'name' => $event->name,
                    'description' => $event->description,
                    'starts_at' => $event->starts_at?->toISOString(),
                    'ends_at' => $event->ends_at?->toISOString(),
                    'role' => $role,
                    'role_label' => $roleLabel,
                    'display_order' => $order,
                    'venue' => $venue === null ? null : [
                        'id' => $venue->getKey(),
                        'name' => $venue->getAttribute('name'),
                    ],
                    'organisations' => $event->organisations->map(fn ($org): array => [
                        'id' => $org->getKey(),
                        'name' => $org->getAttribute('name'),
                    ])->values()->all(),
                    'artists' => $this->peopleOf($event->artists),
                ];
            })->values()->all(),
            'organisations' => $organisations->map(function ($org): array {
                $pivot = $org->getAttribute('pivot');
                $role = $pivot instanceof Pivot ? $pivot->getAttribute('role') : null;
                $roleLabel = $pivot instanceof Pivot ? $pivot->getAttribute('role_label') : null;
                $order = $pivot instanceof Pivot ? (int) ($pivot->getAttribute('display_order') ?? 0) : 0;

                return [
                    'id' => $org->getKey(),
                    'name' => $org->getAttribute('name'),
                    'description' => $org->getAttribute('description'),
                    'role' => $role,
                    'role_label' => $roleLabel,
                    'display_order' => $order,
                ];
            })->values()->all(),
            'following' => $request->user() !== null
                && \App\Models\Follow::query()
                    ->where('user_id', $request->user()->getKey())
                    ->where('followable_type', 'artists')
                    ->where('followable_id', $artist->getKey())
                    ->exists(),
        ]]);
    }

    /**
     * Ordered, labelled people list for a media/event hierarchy.
     *
     * @param  Collection<int, Artist>  $people
     * @return list<array{id: string, name: string, role: ?string, role_label: ?string, display_order: int}>
     */
    private function peopleOf(Collection $people): array
    {
        return $people->map(function (Artist $person): array {
            $pivot = $person->getAttribute('pivot');
            $role = null;
            $roleLabel = null;
            $order = 0;
            if ($pivot instanceof Pivot) {
                $role = $pivot->getAttribute('contribution_role') ?? $pivot->getAttribute('role');
                $roleLabel = $pivot->getAttribute('role_label');
                $order = (int) ($pivot->getAttribute('display_order') ?? 0);
            }

            return [
                'id' => $person->getKey(),
                'name' => $person->name,
                'role' => $role,
                'role_label' => $roleLabel,
                'display_order' => $order,
            ];
        })->sortBy('display_order')->values()->all();
    }
}
