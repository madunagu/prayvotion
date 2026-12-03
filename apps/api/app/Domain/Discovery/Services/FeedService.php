<?php

declare(strict_types=1);

namespace App\Domain\Discovery\Services;

use App\Enums\PublicationStatus;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Media;
use App\Models\PlaybackHistory;
use App\Models\User;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/** Hybrid feed ranking v1 with explainable reasons. Never returns unpublished media. */
final class FeedService
{
    /** @return list<array{media: Media, score: float, reasons: list<string>}> */
    public function build(User $user, int $limit = 20): array
    {
        /** @var Collection<string, array{score: float, reasons: list<string>}> $signals */
        $signals = collect();

        $add = static function (string $id, float $score, string $reason) use ($signals): void {
            $entry = $signals->get($id, ['score' => 0.0, 'reasons' => []]);
            $entry['score'] += $score;
            if (! in_array($reason, $entry['reasons'], true)) {
                $entry['reasons'][] = $reason;
            }
            $signals->put($id, $entry);
        };

        // Followed artists/organisations and their media.
        $followed = Follow::query()
            ->where('user_id', $user->getKey())
            ->whereIn('followable_type', ['artists', 'organisations'])
            ->get(['followable_type', 'followable_id']);
        foreach ($followed as $follow) {
            $column = $follow->followable_type === 'artists' ? 'artist_id' : 'organisation_id';
            $table = $follow->followable_type === 'artists' ? 'media_artists' : 'media_organisations';
            foreach (DB::table($table)->where($column, $follow->followable_id)->pluck('media_id') as $mediaId) {
                $add((string) $mediaId, 3.0, 'followed_entity');
            }
        }

        // Recently played and related media (same genre/language).
        foreach (PlaybackHistory::query()->where('user_id', $user->getKey())->latest('played_at')->limit(20)->get(['media_id']) as $history) {
            $add((string) $history->media_id, 2.0, 'recently_played');
            $source = Media::find($history->media_id);
            if ($source !== null) {
                foreach (Media::query()
                    ->where('primary_language', $source->primary_language)
                    ->whereKeyNot($source->getKey())
                    ->limit(10)
                    ->pluck('id') as $relatedId) {
                    $add((string) $relatedId, 0.5, 'similar_language');
                }
            }
        }

        foreach (Like::query()->where('user_id', $user->getKey())->limit(50)->pluck('media_id') as $likedId) {
            $add((string) $likedId, 1.5, 'liked');
        }

        // New releases and trending (published only).
        foreach (Media::query()->where('publication_status', PublicationStatus::Published)->orderByDesc('published_at')->limit(10)->pluck('id') as $newId) {
            $add((string) $newId, 1.0, 'new_release');
        }
        foreach (Like::query()->selectRaw('media_id, count(*) as total')->groupBy('media_id')->orderByDesc('total')->limit(10)->pluck('media_id') as $trendingId) {
            $add((string) $trendingId, 1.0, 'trending');
        }

        $items = [];
        foreach ($signals->sortByDesc('score') as $mediaId => $signal) {
            $media = Media::query()->find($mediaId);
            // Re-check publication state — never expose unpublished content.
            if ($media === null || $media->publication_status !== PublicationStatus::Published) {
                continue;
            }
            $items[] = ['media' => $media, 'score' => (float) $signal['score'], 'reasons' => $signal['reasons']];
            if (count($items) >= $limit) {
                break;
            }
        }

        return $items;
    }
}
