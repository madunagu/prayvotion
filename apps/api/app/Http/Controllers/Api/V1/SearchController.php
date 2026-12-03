<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Search\SearchResult;
use App\Domain\Search\Services\GlobalSearchService;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\SearchRequest;
use Illuminate\Http\JsonResponse;

class SearchController extends Controller
{
    public function __construct(private readonly GlobalSearchService $search) {}

    public function __invoke(SearchRequest $request): JsonResponse
    {
        $data = $request->validated();
        $filters = array_intersect_key($data, array_flip(['language', 'segment_type', 'media_id']));

        $results = $this->search->search(
            $data['q'],
            $data['scope'] ?? 'all',
            $filters,
            (int) ($data['limit'] ?? 20),
        );

        return response()->json(['data' => array_map(
            static fn (SearchResult $result): array => [
                'type' => $result->type,
                'id' => $result->id,
                'title' => $result->title,
                'excerpt' => $result->excerpt,
                'match_type' => $result->matchType,
                'start_ms' => $result->startMs,
                'end_ms' => $result->endMs,
                'transcript_version' => $result->transcriptVersion,
                'segment_id' => $result->segmentId,
                'language' => $result->language,
            ],
            $results,
        )]);
    }
}
