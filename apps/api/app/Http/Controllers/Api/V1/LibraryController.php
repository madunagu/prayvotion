<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Library\Services\LibraryService;
use App\Http\Controllers\Controller;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Media;
use App\Models\PlaybackHistory;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LibraryController extends Controller
{
    public function __construct(private readonly LibraryService $service) {}

    public function likes(Request $request): JsonResponse
    {
        $ids = Like::query()->where('user_id', $request->user()->getKey())->pluck('media_id');
        $media = Media::query()->whereIn('id', $ids)->published()->get(['id', 'title', 'media_type']);

        return response()->json(['data' => $media]);
    }

    public function like(Request $request): JsonResponse
    {
        $data = $request->validate(['media_id' => ['required', 'ulid']]);
        $this->service->like($request->user(), $data['media_id']);

        return response()->json(['message' => 'Liked.']);
    }

    public function unlike(Request $request, string $mediaId): JsonResponse
    {
        $this->service->unlike($request->user(), $mediaId);

        return response()->json(['message' => 'Unliked.']);
    }

    public function follows(Request $request): JsonResponse
    {
        return response()->json(['data' => Follow::query()
            ->where('user_id', $request->user()->getKey())
            ->get(['followable_type', 'followable_id'])]);
    }

    public function follow(Request $request): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', 'in:artists,organisations,events,users'],
            'entity_id' => ['required', 'ulid'],
        ]);
        $this->service->follow($request->user(), $data['type'], $data['entity_id']);

        return response()->json(['message' => 'Following.']);
    }

    public function unfollow(Request $request, string $type, string $entityId): JsonResponse
    {
        $this->service->unfollow($request->user(), $type, $entityId);

        return response()->json(['message' => 'Unfollowed.']);
    }

    public function history(Request $request): JsonResponse
    {
        return response()->json(['data' => PlaybackHistory::query()
            ->where('user_id', $request->user()->getKey())
            ->latest('played_at')
            ->paginate(20)]);
    }

    public function recordPlay(Request $request): JsonResponse
    {
        $data = $request->validate([
            'media_id' => ['required', 'ulid'],
            'position_ms' => ['required', 'integer', 'min:0'],
            'completed' => ['sometimes', 'boolean'],
            'source' => ['sometimes', 'nullable', 'string', 'max:30'],
        ]);
        $entry = $this->service->recordPlay(
            $request->user(),
            $data['media_id'],
            (int) $data['position_ms'],
            (bool) ($data['completed'] ?? false),
            $data['source'] ?? null,
        );

        return response()->json(['data' => $entry]);
    }

    public function clearHistory(Request $request): JsonResponse
    {
        $deleted = $this->service->clearHistory($request->user());

        return response()->json(['message' => "Cleared {$deleted} history entries."]);
    }
}
