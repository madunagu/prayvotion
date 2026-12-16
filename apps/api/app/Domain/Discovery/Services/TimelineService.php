<?php

declare(strict_types=1);

namespace App\Domain\Discovery\Services;

use App\Enums\PublicationStatus;
use App\Models\Devotional;
use App\Models\Event;
use App\Models\EventAttendee;
use App\Models\User;
use App\Models\WrittenPost;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Carbon;

/** Builds an explainable, public-only timeline across all content types. */
final class TimelineService
{
    public function __construct(
        private readonly FeedService $feed,
        private readonly ContentPresentationService $presentation,
    ) {}

    /**
     * @return array{items: list<array<string, mixed>>, has_more: bool}
     */
    public function paginate(User $user, int $page = 1, int $limit = 20, ?string $categorySlug = null): array
    {
        $page = max($page, 1);
        $limit = max(1, min($limit, 50));
        $offset = ($page - 1) * $limit;

        $items = $this->build($user, $offset + $limit + 1, $categorySlug);
        $slice = array_slice($items, $offset, $limit);

        return [
            'items' => $slice,
            'has_more' => count($items) > $offset + count($slice),
        ];
    }

    /** @return list<array<string, mixed>> */
    public function build(User $user, int $limit = 30, ?string $categorySlug = null): array
    {
        $items = [];

        foreach ($this->feed->build($user, $limit) as $entry) {
            $media = $entry['media'];
            $previewGifUrl = $this->presentation->mediaPreviewGifUrl($media);
            $thumbnailUrl = $this->presentation->mediaThumbnailUrl($media);
            $items[] = [
                'type' => 'media',
                'id' => $media->getKey(),
                'media_id' => $media->getKey(), // backward compatibility
                'title' => $media->title,
                'excerpt' => $media->description,
                'image_url' => $thumbnailUrl ?? $previewGifUrl,
                'published_at' => $media->published_at?->toISOString(),
                'score' => (float) $entry['score'],
                'reasons' => $entry['reasons'],
                'categories' => $media->categorySlugs(),
                'data' => [
                    'media_type' => $media->media_type,
                    'artists' => $media->artists()->pluck('name')->values()->all(),
                    'duration_ms' => $media->duration_ms,
                    'preview_gif_url' => $previewGifUrl,
                    'thumbnail_url' => $thumbnailUrl,
                ],
            ];
        }

        foreach (Event::query()->where('starts_at', '>=', now())->orderBy('starts_at')->limit(10)->get() as $event) {
            /** @var Collection<int, EventAttendee> $attendees */
            $attendees = $event->attendees()->with('user')->limit(7)->get();
            $items[] = [
                'type' => 'event',
                'id' => $event->getKey(),
                'title' => $event->name,
                'excerpt' => $event->description,
                'image_url' => null,
                'published_at' => $event->starts_at?->toISOString(),
                'score' => 1.0,
                'reasons' => ['upcoming_event'],
                'categories' => $event->categorySlugs(),
                'data' => [
                    'starts_at' => $event->starts_at?->toISOString(),
                    'venue_id' => $event->venue_id,
                    'attendee_count' => $event->attendees()->count(),
                    'attendees' => $attendees
                        ->map(fn (EventAttendee $attendee): array => [
                            'name' => $attendee->user()->first()?->getAttribute('name'),
                            'avatar' => null,
                        ])
                        ->values()
                        ->all(),
                ],
            ];
        }

        foreach (WrittenPost::query()->where('publication_status', PublicationStatus::Published)->latest('published_at')->limit($limit)->get() as $post) {
            $images = $this->presentation->postImages($post->load('images'));
            $items[] = [
                'type' => 'post',
                'id' => $post->getKey(),
                'title' => $post->title,
                'excerpt' => $post->excerpt ?? mb_substr($post->body, 0, 160),
                'image_url' => $images[0]['url'] ?? null,
                'published_at' => $post->published_at?->toISOString(),
                'score' => 1.0,
                'reasons' => ['written_post'],
                'categories' => [],
                'data' => [
                    'image_count' => count($images),
                    'body' => $post->body,
                ],
            ];
        }

        foreach (Devotional::query()->where('publication_status', PublicationStatus::Published)->latest('published_at')->limit($limit)->get() as $devotional) {
            $items[] = [
                'type' => 'devotional',
                'id' => $devotional->getKey(),
                'title' => $devotional->title,
                'excerpt' => $devotional->summary,
                'image_url' => $this->presentation->devotionalImageUrl($devotional),
                'published_at' => $devotional->published_at?->toISOString(),
                'score' => 1.0,
                'reasons' => ['devotional'],
                'categories' => [],
                'data' => [
                    'prayer_point_count' => $devotional->prayerPoints()->count(),
                ],
            ];
        }

        usort($items, static function (array $a, array $b): int {
            $aTime = Carbon::parse($a['published_at'] ?? '1970-01-01')->timestamp;
            $bTime = Carbon::parse($b['published_at'] ?? '1970-01-01')->timestamp;

            return $bTime <=> $aTime ?: ($b['score'] <=> $a['score']);
        });

        if ($categorySlug !== null && $categorySlug !== '') {
            $items = array_values(array_filter(
                $items,
                static fn (array $item): bool => in_array($categorySlug, $item['categories'], true),
            ));
        }

        return array_slice($items, 0, $limit);
    }
}
