<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Catalogue\CatalogueTypes;
use App\Domain\Catalogue\Services\DuplicateMatcher;
use App\Domain\Catalogue\Services\NameNormalizer;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CatalogueResource;
use App\Models\Album;
use App\Models\Artist;
use App\Models\Contributor;
use App\Models\Event;
use App\Models\Genre;
use App\Models\Location;
use App\Models\Organisation;
use App\Models\Venue;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;
use InvalidArgumentException;

class CatalogueController extends Controller
{
    public function __construct(
        private readonly DuplicateMatcher $duplicates,
        private readonly NameNormalizer $normalizer,
    ) {}

    public function index(string $type, Request $request): AnonymousResourceCollection
    {
        $modelClass = $this->modelClass($type);
        $query = $modelClass::query()->with('aliases');

        $term = $request->string('q')->toString();
        if ($term !== '') {
            $normalized = $this->normalizer->normalize($term);
            $query->where(function ($builder) use ($normalized): void {
                $builder->where('normalized_name', 'like', '%'.$normalized.'%')
                    ->orWhereHas('aliases', fn ($aliases) => $aliases->where('normalized_alias', 'like', '%'.$normalized.'%'));
            });
        }

        return CatalogueResource::collection($query->paginate(15));
    }

    public function store(string $type, Request $request): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $modelClass = $this->modelClass($type);
        $entity = $modelClass::query()->create($this->validatedAttributes($modelClass, $request));

        return (new CatalogueResource($entity->load('aliases')))
            ->response()
            ->setStatusCode(201);
    }

    public function duplicates(string $type, Request $request): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $modelClass = $this->modelClass($type);
        $data = $request->validate(['q' => ['required', 'string', 'min:2', 'max:255']]);

        $candidates = $this->duplicates->candidates($modelClass, $data['q'])
            ->map(fn (array $candidate): array => [
                'entity' => new CatalogueResource($candidate['entity']),
                'score' => $candidate['score'],
                'reason' => $candidate['reason'],
            ]);

        return response()->json(['data' => $candidates]);
    }

    public function show(string $type, string $id): CatalogueResource
    {
        $modelClass = $this->modelClass($type);

        return new CatalogueResource($modelClass::query()->with('aliases')->findOrFail($id));
    }

    public function update(string $type, string $id, Request $request): CatalogueResource
    {
        Gate::authorize('manage.catalogue');
        $modelClass = $this->modelClass($type);
        $entity = $modelClass::query()->findOrFail($id);
        $entity->fill($this->validatedAttributes($modelClass, $request, true));
        $entity->save();

        return new CatalogueResource($entity->load('aliases'));
    }

    public function storeAlias(string $type, string $id, Request $request): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $entity = $this->findEntity($type, $id);
        $data = $request->validate([
            'alias' => ['required', 'string', 'max:255'],
            'source' => ['sometimes', 'in:user,machine,administrator,imported'],
        ]);

        $alias = $entity->addAlias($data['alias'], $data['source'] ?? 'user');

        return response()->json(['data' => [
            'id' => $alias->getKey(),
            'alias' => $alias->alias,
            'normalized_alias' => $alias->normalized_alias,
            'source' => $alias->source,
        ]], 201);
    }

    public function destroyAlias(string $type, string $id, string $alias): JsonResponse
    {
        Gate::authorize('manage.catalogue');
        $entity = $this->findEntity($type, $id);
        $entity->aliases()->whereKey($alias)->firstOrFail()->delete();

        return response()->json(['message' => 'Alias removed.']);
    }

    /** @return class-string */
    private function modelClass(string $type): string
    {
        try {
            return CatalogueTypes::model($type);
        } catch (InvalidArgumentException) {
            abort(404, 'Unknown catalogue type.');
        }
    }

    /**
     * @return Album|Artist|Contributor|Event|Genre|Location|Organisation|Venue
     */
    private function findEntity(string $type, string $id)
    {
        $modelClass = $this->modelClass($type);

        return $modelClass::query()->findOrFail($id);
    }

    /**
     * @param  class-string  $modelClass
     * @return array<string, mixed>
     */
    private function validatedAttributes(string $modelClass, Request $request, bool $partial = false): array
    {
        $model = new $modelClass;
        $rules = [];

        $nameRules = $partial ? ['sometimes', 'required'] : ['required'];

        foreach ($model->getFillable() as $field) {
            $rules[$field] = match (true) {
                $field === 'name', $field === 'title' => [...$nameRules, 'string', 'max:255'],
                in_array($field, ['description', 'address'], true) => ['nullable', 'string'],
                in_array($field, ['starts_at', 'ends_at', 'released_at'], true) => ['nullable', 'date'],
                in_array($field, ['latitude', 'longitude'], true) => ['nullable', 'numeric'],
                default => ['nullable', 'string', 'max:255'],
            };
        }

        // Album uses `title` as its display name; keep the API consistent.

        return $request->validate($rules);
    }
}
