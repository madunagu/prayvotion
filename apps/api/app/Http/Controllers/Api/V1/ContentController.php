<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Discovery\Services\ContentPresentationService;
use App\Http\Controllers\Controller;
use App\Models\Devotional;
use App\Models\DevotionalPrayerPoint;
use App\Models\DevotionalScriptureReference;
use App\Models\ScriptureReference;
use App\Models\WrittenPost;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\JsonResponse;

class ContentController extends Controller
{
    public function __construct(private readonly ContentPresentationService $presentation) {}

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
