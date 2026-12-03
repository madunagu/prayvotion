<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Discovery\Services\FeedService;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class HomeController extends Controller
{
    public function __construct(private readonly FeedService $feed) {}

    /** Paginated, explainable feed. Never includes unpublished media. */
    public function index(Request $request): JsonResponse
    {
        $data = $request->validate([
            'limit' => ['sometimes', 'integer', 'min:1', 'max:50'],
            'page' => ['sometimes', 'integer', 'min:1'],
        ]);
        $limit = (int) ($data['limit'] ?? 20);
        $page = (int) ($data['page'] ?? 1);
        $all = $this->feed->build($request->user(), $limit * $page);
        $slice = array_slice($all, ($page - 1) * $limit, $limit);

        return response()->json(['data' => array_map(static fn (array $item): array => [
            'media_id' => $item['media']->getKey(),
            'title' => $item['media']->title,
            'media_type' => $item['media']->media_type,
            'score' => (float) $item['score'],
            'reasons' => $item['reasons'],
        ], $slice)]);
    }
}
