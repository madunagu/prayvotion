<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Library\Services\PlaylistService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\PlaylistResource;
use App\Models\Playlist;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use RuntimeException;

class PlaylistController extends Controller
{
    public function __construct(private readonly PlaylistService $service) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        return PlaylistResource::collection(
            Playlist::query()->where('user_id', $request->user()->getKey())->with('items')->latest()->paginate(15)
        );
    }

    public function store(Request $request): PlaylistResource
    {
        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'description' => ['sometimes', 'nullable', 'string'],
        ]);

        return new PlaylistResource($this->service->create($request->user(), $data['title'], $data['description'] ?? null));
    }

    public function show(Request $request, Playlist $playlist): PlaylistResource
    {
        $this->authorize('view', $playlist);

        return new PlaylistResource($playlist->load('items'));
    }

    public function update(Request $request, Playlist $playlist): PlaylistResource
    {
        $this->authorize('update', $playlist);
        $data = $request->validate([
            'title' => ['sometimes', 'string', 'max:255'],
            'description' => ['sometimes', 'nullable', 'string'],
            'visibility' => ['sometimes', 'in:private,public'],
        ]);

        try {
            return new PlaylistResource($this->service->update($request->user(), $playlist, $data)->load('items'));
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }

    public function destroy(Request $request, Playlist $playlist): JsonResponse
    {
        $this->authorize('delete', $playlist);
        try {
            $this->service->delete($request->user(), $playlist);
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }

        return response()->json(['message' => 'Playlist deleted.']);
    }

    public function addItem(Request $request, Playlist $playlist): PlaylistResource
    {
        $this->authorize('update', $playlist);
        $data = $request->validate(['media_id' => ['required', 'ulid']]);
        try {
            $this->service->addItem($request->user(), $playlist, $data['media_id']);
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }

        return new PlaylistResource($playlist->load('items'));
    }

    public function removeItem(Request $request, Playlist $playlist, string $item): PlaylistResource
    {
        $this->authorize('update', $playlist);
        try {
            $this->service->removeItem($request->user(), $playlist, $item);
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }

        return new PlaylistResource($playlist->load('items'));
    }

    public function reorder(Request $request, Playlist $playlist): PlaylistResource
    {
        $this->authorize('update', $playlist);
        $data = $request->validate([
            'item_ids' => ['required', 'array', 'min:1'],
            'item_ids.*' => ['ulid'],
        ]);
        try {
            $this->service->reorder($request->user(), $playlist, $data['item_ids']);
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }

        return new PlaylistResource($playlist->load('items'));
    }
}
