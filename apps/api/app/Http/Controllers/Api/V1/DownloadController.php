<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Downloads\Services\DownloadService;
use App\Http\Controllers\Controller;
use App\Models\Media;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use RuntimeException;

class DownloadController extends Controller
{
    public function __construct(private readonly DownloadService $service) {}

    public function show(Request $request, Media $media): JsonResponse
    {
        $data = $request->validate([
            'mode' => ['sometimes', 'in:audio,video'],
            'rendition_id' => ['sometimes', 'string', 'max:512'],
            'data_saver' => ['sometimes', 'boolean'],
        ]);

        try {
            return response()->json(['data' => $this->service->descriptor(
                $media,
                $data['mode'] ?? 'audio',
                $data['rendition_id'] ?? null,
                (bool) ($data['data_saver'] ?? false),
            )]);
        } catch (RuntimeException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }
    }
}
