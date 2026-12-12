<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Library\Services\EngagementService;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class EngagementController extends Controller
{
    public function __construct(private readonly EngagementService $engagement) {}

    public function toggleLike(Request $request, string $type, string $id): JsonResponse
    {
        return response()->json([
            'data' => $this->engagement->toggleLike($request->user(), $type, $id),
        ]);
    }

    public function recordView(Request $request, string $type, string $id): JsonResponse
    {
        return response()->json([
            'data' => $this->engagement->recordView($request->user(), $type, $id),
        ]);
    }
}
