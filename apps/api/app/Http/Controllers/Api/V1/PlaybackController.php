<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Playback\Exceptions\PlaybackPackageUnavailable;
use App\Domain\Playback\Services\PlaybackDescriptorService;
use App\Http\Controllers\Controller;
use App\Models\Media;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PlaybackController extends Controller
{
    public function __construct(private readonly PlaybackDescriptorService $descriptor) {}

    /** Stable playback descriptor; clients obtain fresh short-lived URLs before expiry. */
    public function show(Request $request, Media $media): JsonResponse
    {
        $privileged = $request->user() !== null
            && ($request->user()->getKey() === $media->owner_id
                || $request->user()->hasPermissionTo('review.submissions'));

        try {
            return response()->json(['data' => $this->descriptor->describe($media, $privileged)]);
        } catch (PlaybackPackageUnavailable $exception) {
            return response()->json(['message' => $exception->getMessage()], 409);
        }
    }
}
