<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Discovery\Services\ContentPresentationService;
use App\Domain\Library\Services\EngagementService;
use App\Http\Controllers\Controller;
use App\Models\Devotional;
use App\Models\DevotionalPrayerPoint;
use App\Models\DevotionalScriptureReference;
use App\Models\ScriptureReference;
use App\Models\WrittenPost;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ContentController extends Controller
{
    public function __construct(private readonly ContentPresentationService $presentation) {}

    public function posts(Request $request): JsonResponse
    {
        $posts = WrittenPost::query()
            ->where('publication_status', 'published')
            ->with('images')
            ->latest('published_at')
            ->paginate(20);
        $engagement = app(EngagementService::class);
        $user = $request->user();

        return response()->json(['data' => $posts->getCollection()->map(
            fn (WrittenPost $post): array => [
                'id' => $post->getKey(),
                'title' => $post->title,
                'excerpt' => $post->excerpt ?? mb_substr($post->body, 0, 160),
                'image_url' => $this->presentation->thumbnailUrl($post),
                'image_count' => $post->images->count(),
                'published_at' => $post->published_at?->toISOString(),
                ...$engagement->summary($user, 'post', (string) $post->getKey()),
            ],
        )->values()->all()]);
    }

    public function devotionals(Request $request): JsonResponse
    {
        $devotionals = Devotional::query()
            ->where('publication_status', 'published')
            ->latest('published_at')
            ->paginate(20);
        $engagement = app(EngagementService::class);
        $user = $request->user();

        return response()->json(['data' => $devotionals->getCollection()->map(
            fn (Devotional $devotional): array => [
                'id' => $devotional->getKey(),
                'title' => $devotional->title,
                'summary' => $devotional->summary,
                'image_url' => $this->presentation->devotionalImageUrl($devotional),
                'published_at' => $devotional->published_at?->toISOString(),
                'prayer_point_count' => $devotional->prayerPoints()->count(),
                ...$engagement->summary($user, 'devotional', (string) $devotional->getKey()),
            ],
        )->values()->all()]);
    }

    public function scriptures(Request $request): JsonResponse
    {
        $data = $request->validate([
            'q' => ['sometimes', 'string', 'max:120'],
            'limit' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        $query = ScriptureReference::query()
            ->whereHas('devotionalLinks.devotional', fn ($q) => $q->where('publication_status', 'published'));

        if (! empty($data['q'])) {
            $term = '%'.$data['q'].'%';
            $query->where(fn ($q) => $q->where('book', 'like', $term)->orWhere('text', 'like', $term));
        }

        $references = $query->orderBy('book')->orderBy('chapter')->limit((int) ($data['limit'] ?? 20))->get();

        return response()->json(['data' => $references->map(
            fn (ScriptureReference $ref): array => [
                'id' => $ref->getKey(),
                'label' => $ref->label(),
                'book' => $ref->book,
                'chapter' => $ref->chapter,
                'verse_start' => $ref->verse_start,
                'verse_end' => $ref->verse_end,
                'translation' => $ref->translation,
                'text' => $ref->text,
                'url' => $ref->url,
            ],
        )->values()->all()]);
    }

    public function post(WrittenPost $post): JsonResponse
    {
        abort_unless($post->isPublic(), 404);

        return response()->json(['data' => [
            'id' => $post->getKey(),
            'type' => 'post',
            'title' => $post->title,
            'body' => $post->body,
            'excerpt' => $post->excerpt,
            'published_at' => $post->published_at?->toISOString(),
            ...app(EngagementService::class)->summary(request()->user(), 'post', (string) $post->getKey()),
            'images' => $this->presentation->postImages($post->load('images')),
        ]]);
    }

    public function devotional(Devotional $devotional): JsonResponse
    {
        abort_unless($devotional->isPublic(), 404);

        /** @var Collection<int, DevotionalScriptureReference> $themeLinks */
        $themeLinks = DevotionalScriptureReference::query()
            ->where('devotional_id', $devotional->getKey())
            ->where('relation', 'theme')
            ->with('scripture')
            ->get();
        $themeScriptures = $themeLinks->map(fn (DevotionalScriptureReference $link): array => $this->scripture($link));
        $themeScriptures = $themeScriptures->filter(fn (array $s): bool => $s['id'] !== null)->values();

        /** @var Collection<int, DevotionalPrayerPoint> $pointModels */
        $pointModels = $devotional->prayerPoints()->with('scriptureLinks.scripture')->get();
        $points = $pointModels->map(function (DevotionalPrayerPoint $point) {
            /** @var Collection<int, DevotionalScriptureReference> $pointLinks */
            $pointLinks = $point->scriptureLinks;

            return [
                'id' => $point->getKey(),
                'sequence' => $point->sequence,
                'title' => $point->title,
                'body' => $point->body,
                'scriptures' => $pointLinks
                    ->map(fn (DevotionalScriptureReference $link): array => $this->scripture($link))
                    ->filter(fn (array $s): bool => $s['id'] !== null)
                    ->values()
                    ->all(),
            ];
        });

        return response()->json(['data' => [
            'id' => $devotional->getKey(),
            'type' => 'devotional',
            'title' => $devotional->title,
            'summary' => $devotional->summary,
            'body' => $devotional->body,
            'image_url' => $this->presentation->devotionalImageUrl($devotional),
            'published_at' => $devotional->published_at?->toISOString(),
            ...app(EngagementService::class)->summary(request()->user(), 'devotional', (string) $devotional->getKey()),
            'theme_scriptures' => $themeScriptures->all(),
            'prayer_points' => $points->all(),
        ]]);
    }

    /** @return array{id: ?string, label: string, text: ?string, translation: string, context: ?string} */
    private function scripture(DevotionalScriptureReference $link): array
    {
        /** @var ScriptureReference|null $scripture */
        $scripture = $link->scripture;

        return [
            'id' => $scripture?->getKey(),
            'label' => $scripture?->label() ?? '',
            'text' => $scripture?->text,
            'translation' => $scripture === null ? 'KJV' : $scripture->translation,
            'context' => $link->context,
        ];
    }
}
