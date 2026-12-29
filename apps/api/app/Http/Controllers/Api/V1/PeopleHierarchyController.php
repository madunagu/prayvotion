<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Artist;
use App\Models\Event;
use App\Models\Media;
use App\Models\Organisation;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

/**
 * Writes for the people hierarchy (manage.catalogue only):
 *  - media artists already have endpoints via MediaLinkController; this adds
 *    the three hierarchy editors uniformly:
 *      PUT    /media/{media}/artists/order          (ordered people list)
 *      POST   /events/{event}/artists               (feature a minister)
 *      PUT    /events/{event}/artists/order         (reorder featured)
 *      DELETE /events/{event}/artists/{artist}
 *      POST   /organisations/{org}/artists          (church team join)
 *      PUT    /organisations/{org}/artists/order    (reorder team)
 *      DELETE /organisations/{org}/artists/{artist}
 * Every payload is an ordered list: [{artist_id, role?, role_label?}, ...]
 * where list position becomes display_order. Atomic (transaction).
 */
final class PeopleHierarchyController extends Controller
{
    public function setEventArtists(Request $request, Event $event): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $sync = $this->validatedPeople($request);
        $this->syncPeople($event->artists(), $sync);

        return response()->json(['data' => $this->eventArtists($event->fresh())]);
    }

    public function setOrganisationTeam(Request $request, Organisation $organisation): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $sync = $this->validatedPeople($request);
        $this->syncPeople($organisation->artists(), $sync);

        return response()->json(['data' => $this->teamOf($organisation->fresh())]);
    }

    public function setMediaArtists(Request $request, Media $media): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $sync = $this->validatedPeople($request, 'contribution_role');
        $this->syncPeople($media->artists(), $sync, 'contribution_role');

        /** @var Collection<int, Artist> $people */
        $people = $media->fresh()->artists()->get();

        return response()->json(['data' => $people->map(fn (Artist $a): array => $this->person($a))->values()->all()]);
    }

    public function detachEventArtist(Event $event, Artist $artist): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $event->artists()->detach($artist->getKey());

        return response()->json(['message' => 'Minister removed from event.']);
    }

    public function detachTeamMember(Organisation $organisation, Artist $artist): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $organisation->artists()->detach($artist->getKey());

        return response()->json(['message' => 'Minister removed from team.']);
    }

    /**
     * @return array<string, array{role: ?string, role_label: ?string, display_order: int}>
     */
    private function validatedPeople(Request $request, string $roleKey = 'role'): array
    {
        $data = $request->validate([
            'people' => ['required', 'array', 'min:0', 'max:200'],
            'people.*.artist_id' => ['required', 'ulid', 'exists:artists,id'],
            'people.*.role' => ['nullable', 'string', 'max:60'],
            'people.*.contribution_role' => ['nullable', 'string', 'max:60'],
            'people.*.role_label' => ['nullable', 'string', 'max:120'],
        ]);

        $sync = [];
        foreach ($data['people'] as $index => $person) {
            $role = $person[$roleKey] ?? $person['role'] ?? $person['contribution_role'] ?? null;
            $sync[$person['artist_id']] = [
                'role' => $role,
                'role_label' => $person['role_label'] ?? null,
                'display_order' => $index,
            ];
        }

        return $sync;
    }

    /**
     * @param  array<string, array{role: ?string, role_label: ?string, display_order: int}>  $sync
     */
    private function syncPeople(BelongsToMany $relation, array $sync, string $roleColumn = 'role'): void
    {
        $rows = [];
        foreach ($sync as $artistId => $pivot) {
            $row = $pivot;
            if ($roleColumn !== 'role') {
                $row['contribution_role'] = $row['role'];
                unset($row['role']);
            }
            $rows[$artistId] = $row;
        }

        DB::transaction(function () use ($relation, $rows): void {
            $relation->sync($rows);
        });
    }

    /** @return array{id: string, name: string, role: ?string, role_label: ?string, display_order: int} */
    private function person(Artist $artist): array
    {
        $pivot = $artist->getAttribute('pivot');

        return [
            'id' => $artist->getKey(),
            'name' => $artist->getAttribute('name'),
            'role' => $pivot?->getAttribute('contribution_role') ?? $pivot?->getAttribute('role'),
            'role_label' => $pivot?->getAttribute('role_label'),
            'display_order' => (int) ($pivot?->getAttribute('display_order') ?? 0),
        ];
    }

    /** @return list<array{id: string, name: string, role: ?string, role_label: ?string, display_order: int}> */
    private function eventArtists(Event $event): array
    {
        /** @var Collection<int, Artist> $people */
        $people = $event->artists()->get();

        return $people->map(fn (Artist $a): array => $this->person($a))->values()->all();
    }

    /** @return list<array{id: string, name: string, role: ?string, role_label: ?string, display_order: int}> */
    private function teamOf(Organisation $organisation): array
    {
        /** @var Collection<int, Artist> $people */
        $people = $organisation->artists()->get();

        return $people->map(fn (Artist $a): array => $this->person($a))->values()->all();
    }
}
