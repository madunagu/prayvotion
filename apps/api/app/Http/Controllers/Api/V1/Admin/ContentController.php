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

    private function assertAdmin(Request $request): void
    {
        $user = $request->user();
        if (! $user->hasPermissionTo('review.submissions') && ! $user->hasPermissionTo('manage.system')) {
            abort(403);
        }
    }
}
