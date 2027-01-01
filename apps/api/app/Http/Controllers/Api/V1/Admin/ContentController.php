<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\Artist;
use App\Models\Categorizable;
use App\Models\Category;
use App\Models\Comment;
use App\Models\Devotional;
use App\Models\EntityImage;
use App\Models\Event;
use App\Models\Media;
use App\Models\Organisation;
use App\Models\Playlist;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use App\Models\WrittenPost;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class ContentController extends Controller
{
    public function posts(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        $p = WrittenPost::query()->with('images')->latest()->paginate($request->integer('per_page', 20));

        return response()->json($p);
    }

    public function showPost(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $post = WrittenPost::query()->with('images')->findOrFail($id);

        return response()->json(['data' => $post]);
    }

    public function storePost(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'body' => ['nullable', 'string'],
            'excerpt' => ['nullable', 'string', 'max:1000'],
            'publication_status' => ['nullable', 'string'],
            'images' => ['nullable', 'array'],
            'images.*.image_url' => ['nullable', 'string', 'max:2000'],
            'images.*.caption' => ['nullable', 'string', 'max:255'],
        ]);
        $post = DB::transaction(function () use ($data, $request) {
            $post = WrittenPost::create([
                'author_id' => $request->user()->id,
                'title' => $data['title'],
                'body' => $data['body'] ?? null,
                'excerpt' => $data['excerpt'] ?? null,
                'publication_status' => $data['publication_status'] ?? 'draft',
            ]);
            $this->syncPostImages($post, $data['images'] ?? []);

            return $post;
        });

        return response()->json(['data' => $post->load('images')], 201);
    }

    public function updatePost(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $post = WrittenPost::query()->findOrFail($id);
        $data = $request->validate([
            'title' => ['sometimes', 'string', 'max:255'],
            'body' => ['nullable', 'string'],
            'excerpt' => ['nullable', 'string', 'max:1000'],
            'publication_status' => ['nullable', 'string'],
            'images' => ['nullable', 'array'],
            'images.*.image_url' => ['nullable', 'string', 'max:2000'],
            'images.*.caption' => ['nullable', 'string', 'max:255'],
        ]);
        DB::transaction(function () use ($post, $data) {
            $post->update(collect($data)->only(['title', 'body', 'excerpt', 'publication_status'])->all());
            if (array_key_exists('images', $data)) {
                $this->syncPostImages($post, $data['images'] ?? []);
            }
        });

        return response()->json(['data' => $post->fresh()->load('images')]);
    }

    public function deletePost(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        WrittenPost::query()->findOrFail($id)->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function devotionals(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $p = Devotional::query()->latest()->paginate($request->integer('per_page', 20));

        return response()->json($p);
    }

    public function showDevotional(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Devotional::query()->findOrFail($id)]);
    }

    public function storeDevotional(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'summary' => ['nullable', 'string'],
            'body' => ['nullable', 'string'],
            'image_url' => ['nullable', 'string', 'max:2000'],
            'publication_status' => ['nullable', 'string'],
        ]);
        $data['author_id'] = $request->user()->id;
        $d = Devotional::create($data);

        return response()->json(['data' => $d], 201);
    }

    public function updateDevotional(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $d = Devotional::query()->findOrFail($id);
        $data = $request->validate([
            'title' => ['sometimes', 'string', 'max:255'],
            'summary' => ['nullable', 'string'],
            'body' => ['nullable', 'string'],
            'image_url' => ['nullable', 'string', 'max:2000'],
            'publication_status' => ['nullable', 'string'],
        ]);
        $d->update($data);

        return response()->json(['data' => $d->fresh()]);
    }

    public function deleteDevotional(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        Devotional::query()->findOrFail($id)->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function tracks(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        $p = Media::query()->latest()->paginate($request->integer('per_page', 20), ['id', 'title', 'media_type', 'publication_status', 'duration_ms', 'created_at', 'published_at']);

        return response()->json($p);
    }

    public function showTrack(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $media = Media::query()->with(['artists', 'genres', 'organisations'])->findOrFail($id);
        $categories = $media->categories();
        $transcript = $media->transcripts()->where('is_current', true)->with('segments')->first();
        $thumbnail = $media->mediaAssets()->where('asset_type', 'thumbnail')->latest()->first();

        return response()->json(['data' => [
            'media' => $media,
            'categories' => $categories,
            'transcript' => $transcript,
            'thumbnail' => $thumbnail,
        ]]);
    }

    public function updateTrack(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $media = Media::findOrFail($id);
        $data = $request->validate([
            'title' => ['sometimes', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:5000'],
            'artist_ids' => ['nullable', 'array'],
            'artist_ids.*' => ['string'],
            'category_ids' => ['nullable', 'array'],
            'category_ids.*' => ['string'],
            'lyrics' => ['nullable', 'string'],
        ]);
        DB::transaction(function () use ($media, $data, $request) {
            $media->update(collect($data)->only(['title', 'description'])->all());
            if (array_key_exists('artist_ids', $data)) {
                $sync = [];
                foreach (($data['artist_ids'] ?? []) as $i => $artistId) {
                    $sync[$artistId] = ['display_order' => $i, 'contribution_role' => 'featured'];
                }
                $media->artists()->sync($sync);
            }
            if (array_key_exists('category_ids', $data)) {
                $this->syncCategories('media', $media->id, $data['category_ids'] ?? []);
            }
            if (array_key_exists('lyrics', $data) && $data['lyrics'] !== null) {
                $this->upsertLyrics($media, (string) $data['lyrics'], $request->user()->id);
            }
        });

        return $this->showTrack($request, $id);
    }

    public function deleteTrack(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        Media::findOrFail($id)->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function events(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $p = Event::query()->with(['artists', 'organisations', 'venue'])->latest()->paginate($request->integer('per_page', 20));

        return response()->json($p);
    }

    public function showEvent(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $event = Event::query()->with(['artists', 'organisations', 'venue'])->findOrFail($id);

        return response()->json(['data' => [
            'event' => $event,
            'categories' => $event->categories(),
        ]]);
    }

    public function storeEvent(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $this->validateEvent($request);
        $event = DB::transaction(function () use ($data) {
            $event = Event::create(collect($data)->only(['name', 'description', 'starts_at', 'ends_at', 'venue_id'])->all());
            $this->syncEventRelations($event, $data);

            return $event;
        });

        return response()->json(['data' => $event->load(['artists', 'organisations', 'venue'])], 201);
    }

    public function updateEvent(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $event = Event::query()->findOrFail($id);
        $data = $this->validateEvent($request, true);
        DB::transaction(function () use ($event, $data) {
            $event->update(collect($data)->only(['name', 'description', 'starts_at', 'ends_at', 'venue_id'])->all());
            $this->syncEventRelations($event, $data);
        });

        return $this->showEvent($request, $id);
    }

    public function deleteEvent(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        Event::query()->findOrFail($id)->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function playlists(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $p = Playlist::query()->withCount('items')->latest()->paginate($request->integer('per_page', 20), ['id', 'title', 'description', 'visibility', 'owner_id', 'created_at']);

        return response()->json($p);
    }

    public function showPlaylist(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Playlist::query()->withCount('items')->findOrFail($id)]);
    }

    public function storePlaylist(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $request->validate(['title' => ['required', 'string', 'max:255'], 'description' => ['nullable', 'string'], 'visibility' => ['nullable', 'string', 'max:40']]);
        $data['user_id'] = $request->user()->id;
        $p = Playlist::create($data);

        return response()->json(['data' => $p], 201);
    }

    public function updatePlaylist(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $p = Playlist::query()->findOrFail($id);
        $data = $request->validate(['title' => ['sometimes', 'string', 'max:255'], 'description' => ['nullable', 'string'], 'visibility' => ['nullable', 'string', 'max:40']]);
        $p->update($data);

        return response()->json(['data' => $p->fresh()]);
    }

    public function deletePlaylist(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        Playlist::query()->findOrFail($id)->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function artists(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $q = Artist::query()->orderBy('name');
        if ($search = $request->query('q')) {
            $q->where('name', 'ilike', "%{$search}%");
        }

        $p = $q->paginate($request->integer('per_page', 50), ['id', 'name', 'description', 'created_at']);

        return response()->json($p);
    }

    public function categories(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        $p = Category::query()->orderBy('name')->paginate($request->integer('per_page', 100));

        return response()->json($p);
    }

    public function comments(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        $p = Comment::query()->latest()->paginate($request->integer('per_page', 20));

        return response()->json($p);
    }

    public function organisations(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $q = Organisation::query()->orderBy('name');
        if ($search = $request->query('q')) {
            $q->where('name', 'ilike', "%{$search}%");
        }

        $p = $q->paginate($request->integer('per_page', 50));

        return response()->json($p);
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

    private function validateEvent(Request $request, bool $partial = false): array
    {
        $req = $partial ? 'sometimes' : 'required';

        return $request->validate([
            'name' => [$req, 'string', 'max:255'],
            'description' => ['nullable', 'string'],
            'starts_at' => ['nullable', 'date'],
            'ends_at' => ['nullable', 'date'],
            'venue_id' => ['nullable', 'string'],
            'artist_ids' => ['nullable', 'array'],
            'artist_ids.*' => ['string'],
            'organisation_ids' => ['nullable', 'array'],
            'organisation_ids.*' => ['string'],
            'category_ids' => ['nullable', 'array'],
            'category_ids.*' => ['string'],
            'image_urls' => ['nullable', 'array'],
            'image_urls.*' => ['string', 'max:2000'],
        ]);
    }

    private function syncEventRelations(Event $event, array $data): void
    {
        if (array_key_exists('artist_ids', $data)) {
            $sync = [];
            foreach (($data['artist_ids'] ?? []) as $i => $artistId) {
                $sync[$artistId] = ['display_order' => $i, 'role' => 'featured'];
            }
            $event->artists()->sync($sync);
        }
        if (array_key_exists('organisation_ids', $data)) {
            $sync = [];
            foreach (($data['organisation_ids'] ?? []) as $i => $orgId) {
                $sync[$orgId] = ['display_order' => $i, 'role' => 'host'];
            }
            $event->organisations()->sync($sync);
        }
        if (array_key_exists('category_ids', $data)) {
            $this->syncCategories('event', $event->id, $data['category_ids'] ?? []);
        }
    }

    private function syncCategories(string $type, string $id, array $categoryIds): void
    {
        Categorizable::query()->where('categorizable_type', $type)->where('categorizable_id', $id)->delete();
        foreach (array_values(array_unique($categoryIds)) as $catId) {
            if (! $catId) {
                continue;
            }
            Categorizable::query()->create(['category_id' => $catId, 'categorizable_type' => $type, 'categorizable_id' => $id]);
        }
    }

    private function syncPostImages(WrittenPost $post, array $images): void
    {
        $post->images()->delete();
        foreach (array_values($images) as $i => $img) {
            $url = trim((string) ($img['image_url'] ?? ''));
            if ($url === '') {
                continue;
            }
            $post->images()->create([
                'sequence' => $i,
                'image_url' => $url,
                'image_object_key' => null,
                'caption' => $img['caption'] ?? null,
                'alt_text' => $img['caption'] ?? null,
            ]);
        }
    }

    private function upsertLyrics(Media $media, string $lyrics, string $userId): void
    {
        $text = trim($lyrics);
        $lines = array_values(array_filter(array_map('trim', preg_split('/\R+/', $text) ?: []), fn ($l) => $l !== ''));
        $current = $media->transcripts()->where('is_current', true)->first();
        if ($current) {
            $current->segments()->delete();
            foreach ($lines as $i => $line) {
                TranscriptSegment::query()->create([
                    'transcript_id' => $current->id,
                    'media_id' => $media->id,
                    'sequence' => $i,
                    'start_ms' => $i * 3000,
                    'end_ms' => ($i + 1) * 3000,
                    'text' => $line,
                    'confidence' => 1,
                ]);
            }

            return;
        }
        $t = Transcript::query()->create([
            'media_id' => $media->id,
            'language' => $media->primary_language ?? 'en',
            'source_type' => 'administrator',
            'status' => 'verified',
            'version_number' => 1,
            'is_current' => true,
            'created_by' => $userId,
        ]);
        foreach ($lines as $i => $line) {
            TranscriptSegment::query()->create([
                'transcript_id' => $t->id,
                'media_id' => $media->id,
                'sequence' => $i,
                'start_ms' => $i * 3000,
                'end_ms' => ($i + 1) * 3000,
                'text' => $line,
                'confidence' => 1,
            ]);
        }
    }

    private function assertAdmin(Request $request): void
    {
        $user = $request->user();
        if (! $user->hasPermissionTo('review.submissions') && ! $user->hasPermissionTo('manage.system')) {
            abort(403);
        }
    }

    public function showArtist(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Artist::query()->with(['images'])->findOrFail($id)]);
    }

    public function storeArtist(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $request->validate(['name' => ['required', 'string', 'max:255'], 'description' => ['nullable', 'string']]);
        $a = Artist::create($data);
        $this->syncImages('artist', $a->id, $request->input('image_urls'));

        return response()->json(['data' => $a->load('images')], 201);
    }

    public function updateArtist(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $a = Artist::query()->findOrFail($id);
        $data = $request->validate(['name' => ['sometimes', 'string', 'max:255'], 'description' => ['nullable', 'string']]);
        $a->update($data);
        $this->syncImages('artist', $a->id, $request->input('image_urls'));

        return response()->json(['data' => $a->fresh(['images'])]);
    }

    public function deleteArtist(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $a = Artist::query()->findOrFail($id);
        EntityImage::query()->where('imageable_type', 'artist')->where('imageable_id', $a->id)->delete();
        $a->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function showComment(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);

        return response()->json(['data' => Comment::query()->findOrFail($id)]);
    }

    public function updateComment(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        $c = Comment::query()->findOrFail($id);
        $data = $request->validate(['body' => ['sometimes', 'string'], 'is_hidden' => ['sometimes', 'boolean']]);
        $c->update($data);

        return response()->json(['data' => $c->fresh()]);
    }

    public function deleteComment(Request $request, string $id): JsonResponse
    {
        $this->assertAdmin($request);
        Comment::query()->findOrFail($id)->delete();

        return response()->json(['message' => 'Deleted.']);
    }

    public function uploadImage(Request $request): JsonResponse
    {
        $this->assertAdmin($request);
        $request->validate(['file' => ['required', 'file', 'image', 'max:10240']]);
        $file = $request->file('file');
        $path = $file->store('admin-images', 'public');
        $url = Storage::disk('public')->url($path);

        return response()->json(['data' => ['path' => $path, 'url' => $url]]);
    }

    private function syncImages(string $type, string $id, mixed $urls): void
    {
        if (! is_array($urls)) {
            return;
        }
        EntityImage::query()->where('imageable_type', $type)->where('imageable_id', $id)->delete();
        foreach (array_values($urls) as $i => $url) {
            $u = is_string($url) ? trim($url) : '';
            if ($u === '') {
                continue;
            }
            EntityImage::create(['imageable_type' => $type, 'imageable_id' => $id, 'image_url' => $u, 'sequence' => $i]);
        }
    }
}
