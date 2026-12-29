<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Library\Services\EngagementService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CategoryResource;
use App\Http\Resources\Api\V1\CommentResource;
use App\Http\Resources\Api\V1\MediaResource;
use App\Models\Artist;
use App\Models\Categorizable;
use App\Models\Category;
use App\Models\Event;
use App\Models\EventAttendee;
use App\Models\Media;
use App\Models\Organisation;
use App\Models\Venue;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Relations\Pivot;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class BrowseController extends Controller
{
    public function media(Request $request): AnonymousResourceCollection
    {
        $data = $request->validate([
            'category' => ['sometimes', 'string', 'max:80'],
            'type' => ['sometimes', 'string', 'in:audio,video'],
        ]);
        $query = Media::query()->published()->with(['artists', 'events', 'organisations', 'genres']);

        if (isset($data['type'])) {
            $query->where('media_type', $data['type']);
        }

        if (isset($data['category'])) {
            $ids = $this->categoryTargetIds('media', $data['category']);
            $query->whereIn('id', $ids);
        }

        return MediaResource::collection($query->latest('published_at')->paginate(20));
    }

    public function events(Request $request): LengthAwarePaginator
    {
        $data = $request->validate(['category' => ['sometimes', 'string', 'max:80']]);
        $query = Event::query()->where('starts_at', '>=', now())->orderBy('starts_at');

        if (isset($data['category'])) {
            $query->whereIn('id', $this->categoryTargetIds('event', $data['category']));
        }

        return $query->paginate(20);
    }

    public function attending(Request $request): JsonResponse
    {
        $events = Event::query()
            ->whereHas('attendees', fn ($query) => $query->where('user_id', $request->user()->getKey()))
            ->where('starts_at', '>=', now())
            ->orderBy('starts_at')
            ->get();

        return response()->json(['data' => $events]);
    }

    public function event(Request $request, Event $event): JsonResponse
    {
        abort_unless($event->starts_at === null || $event->starts_at >= now(), 404);

        /** @var Venue|null $venue */
        $venue = $event->venue()->first();
        /** @var Collection<int, Organisation> $organisations */
        $organisations = $event->organisations()->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order')->get();
        /** @var Collection<int, Artist> $artists */
        $artists = $event->artists()->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order')->get();
        /** @var Collection<int, EventAttendee> $attendees */
        $attendees = $event->attendees()->with('user')->latest()->limit(7)->get();

        return response()->json(['data' => [
            'id' => $event->getKey(),
            'name' => $event->name,
            'description' => $event->description,
            'starts_at' => $event->starts_at?->toISOString(),
            'ends_at' => $event->ends_at?->toISOString(),
            'venue_id' => $event->venue_id,
            'venue' => $venue === null ? null : [
                'id' => $venue->getKey(),
                'name' => $venue->getAttribute('name'),
                'address' => $venue->getAttribute('address'),
            ],
            'organisations' => $organisations->map(function (Organisation $organisation): array {
                $pivot = $organisation->getAttribute('pivot');

                return [
                    'id' => $organisation->getKey(),
                    'name' => $organisation->getAttribute('name'),
                    'description' => $organisation->getAttribute('description'),
                    'role' => $pivot instanceof Pivot ? $pivot->getAttribute('role') : null,
                    'role_label' => $pivot instanceof Pivot ? $pivot->getAttribute('role_label') : null,
                    'display_order' => $pivot instanceof Pivot ? (int) ($pivot->getAttribute('display_order') ?? 0) : 0,
                ];
            })->values()->all(),
            'artists' => $artists->map(function (Artist $artist): array {
                $pivot = $artist->getAttribute('pivot');

                return [
                    'id' => $artist->getKey(),
                    'name' => $artist->getAttribute('name'),
                    'role' => $pivot instanceof Pivot ? $pivot->getAttribute('role') : null,
                    'role_label' => $pivot instanceof Pivot ? $pivot->getAttribute('role_label') : null,
                    'display_order' => $pivot instanceof Pivot ? (int) ($pivot->getAttribute('display_order') ?? 0) : 0,
                ];
            })->values()->all(),
            'featured' => $artists->map(function (Artist $artist): array {
                $pivot = $artist->getAttribute('pivot');

                return [
                    'id' => $artist->getKey(),
                    'name' => $artist->getAttribute('name'),
                    'role' => $pivot instanceof Pivot ? $pivot->getAttribute('role') : null,
                    'role_label' => $pivot instanceof Pivot ? $pivot->getAttribute('role_label') : null,
                    'display_order' => $pivot instanceof Pivot ? (int) ($pivot->getAttribute('display_order') ?? 0) : 0,
                ];
            })->values()->all(),
            // Events have no image media in this schema yet; the empty list
            // keeps the detail contract stable for the client image slider.
            'images' => [],
            'attending' => $event->isAttending($request->user()?->getKey()),
            'attendee_count' => $event->attendeeCount(),
            ...app(EngagementService::class)
                ->summary($request->user(), 'event', (string) $event->getKey()),
            'attendees' => $attendees->map(
                fn (EventAttendee $attendee): array => [
                    'name' => $attendee->user()->first()?->getAttribute('name'),
                ],
            )->values()->all(),
            'categories' => CategoryResource::collection(
                $event->categories()->sortBy('name')->values(),
            ),
            'comments' => CommentResource::collection(
                $event->comments()
                    ->whereNull('parent_id')
                    ->where('status', 'visible')
                    ->with('author')
                    ->withCount('replies')
                    ->latest()
                    ->paginate(20),
            ),
        ]]);
    }

    /** @return list<string> */
    private function categoryTargetIds(string $type, string $slug): array
    {
        $category = Category::query()->where('slug', $slug)->first();
        if ($category === null) {
            return [];
        }

        return Categorizable::query()
            ->where('category_id', $category->getKey())
            ->where('categorizable_type', $type)
            ->pluck('categorizable_id')
            ->values()
            ->all();
    }
}
