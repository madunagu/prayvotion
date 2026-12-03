<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Album;
use App\Models\Artist;
use App\Models\Event;
use App\Models\Genre;
use App\Models\Media;
use App\Models\Organisation;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class MediaLinkController extends Controller
{
    /** Allowed media↔catalogue relations and their pivot key/extra columns. */
    private const RELATIONS = [
        'artists' => ['model' => Artist::class, 'key' => 'artist_id', 'extra' => ['contribution_role', 'display_order']],
        'events' => ['model' => Event::class, 'key' => 'event_id', 'extra' => ['role']],
        'organisations' => ['model' => Organisation::class, 'key' => 'organisation_id', 'extra' => ['role']],
        'genres' => ['model' => Genre::class, 'key' => 'genre_id', 'extra' => ['role']],
        'albums' => ['model' => Album::class, 'key' => 'album_id', 'extra' => ['disc_number', 'track_number']],
    ];

    public function attach(Request $request, Media $media, string $relation): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $config = $this->relation($relation);

        $rules = ['entity_id' => ['required', 'ulid']];
        foreach ($config['extra'] as $field) {
            $rules[$field] = in_array($field, ['display_order', 'disc_number', 'track_number'], true)
                ? ['nullable', 'integer', 'min:0']
                : ['nullable', 'string', 'max:60'];
        }
        $data = $request->validate($rules);

        $entity = $config['model']::query()->findOrFail($data['entity_id']);
        $pivot = [];
        foreach ($config['extra'] as $field) {
            if (array_key_exists($field, $data)) {
                $pivot[$field] = $data[$field];
            }
        }

        $exists = $media->{$relation}()->where($config['key'], $entity->getKey())->exists();
        if (! $exists) {
            $media->{$relation}()->attach($entity->getKey(), $pivot);
        }

        return response()->json(['message' => 'Entity linked.', 'linked' => ! $exists], $exists ? 200 : 201);
    }

    public function detach(Media $media, string $relation, string $entityId): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $config = $this->relation($relation);

        $media->{$relation}()->detach($entityId);

        return response()->json(['message' => 'Entity unlinked.']);
    }

    /** @return array{model: class-string, key: string, extra: array<int, string>} */
    private function relation(string $relation): array
    {
        if (! isset(self::RELATIONS[$relation])) {
            abort(404, 'Unknown relation.');
        }

        return self::RELATIONS[$relation];
    }
}
