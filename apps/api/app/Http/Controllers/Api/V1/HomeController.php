<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Discovery\Services\TimelineService;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class HomeController extends Controller
{
    public function __construct(private readonly TimelineService $timeline) {}

    /** Paginated, explainable timeline. Never includes unpublished media. */
    public function index(Request $request): JsonResponse
    {
        $data = $request->validate([
            'limit' => ['sometimes', 'integer', 'min:1', 'max:50'],
            'page' => ['sometimes', 'integer', 'min:1'],
            'category' => ['sometimes', 'string', 'max:80'],
        ]);
        $limit = (int) ($data['limit'] ?? 20);
        $page = (int) ($data['page'] ?? 1);
        $all = $this->timeline->build(
            $request->user(),
            $limit * $page,
            $data['category'] ?? null,
        );

        return response()->json([
            'data' => array_slice($all, ($page - 1) * $limit, $limit),
        ]);
    }
}
