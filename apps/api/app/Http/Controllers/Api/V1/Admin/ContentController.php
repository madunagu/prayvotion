<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\Artist;
use App\Models\Category;
use App\Models\Comment;
use App\Models\Devotional;
use App\Models\Event;
use App\Models\Media;
use App\Models\Organisation;
use App\Models\Playlist;
use App\Models\Post;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ContentController extends Controller
{
    public function posts(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Post::query()->latest()->limit(50)->get()]);
    }

    public function devotionals(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Devotional::query()->latest()->limit(50)->get()]);
    }

    public function tracks(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Media::query()->latest()->limit(50)->get(['id', 'title', 'media_type', 'publication_status', 'duration_ms', 'created_at', 'published_at'])]);
    }

    public function events(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Event::query()->latest()->limit(50)->get()]);
    }

    public function playlists(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Playlist::query()->withCount('items')->latest()->limit(50)->get(['id', 'title', 'visibility', 'owner_id', 'created_at'])]);
    }

    public function artists(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Artist::query()->latest()->limit(50)->get(['id', 'name', 'slug', 'created_at'])]);
    }

    public function categories(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Category::query()->orderBy('name')->get()]);
    }

    public function comments(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Comment::query()->latest()->limit(50)->get()]);
    }

    public function updateTrack(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $media = Media::findOrFail($id);
        $data = $request->validate([
            'title' => ['sometimes', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:5000'],
        ]);
        $media->update($data);

        return response()->json(['data' => $media->fresh()]);
    }

    public function deleteTrack(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $media = Media::findOrFail($id);
        $media->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function organisations(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Organisation::query()->latest()->limit(100)->get()]);
    }

    public function storeOrganisation(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $request->validate(['name' => ['required', 'string', 'max:255'], 'description' => ['nullable', 'string', 'max:5000']]);
        $org = Organisation::create($data);

        return response()->json(['data' => $org], 201);
    }

    public function updateOrganisation(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $org = Organisation::findOrFail($id);
        $data = $request->validate(['name' => ['sometimes', 'string', 'max:255'], 'description' => ['nullable', 'string', 'max:5000']]);
        $org->update($data);

        return response()->json(['data' => $org]);
    }

    public function deleteOrganisation(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $org = Organisation::findOrFail($id);
        $org->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    private function assertAdmin(Request $request): void
    {
        $user = $request->user();
        if (! $user->hasPermissionTo('review.submissions') && ! $user->hasPermissionTo('manage.system')) {
            abort(403);
        }
    }
}
