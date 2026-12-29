<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\MediaResource;
use App\Models\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class MediaController extends Controller
{
    /** Signed-in user's own media ("My songs"), newest first. Private until approved. */
    public function mine(Request $request): AnonymousResourceCollection
    {
        $media = Media::query()
            ->where('owner_id', $request->user()->getKey())
            ->with(['artists', 'processingStages'])
            ->latest()
            ->paginate(30);

        return MediaResource::collection($media);
    }

    public function show(Media $media): MediaResource
    {
        // Enforced server-side: unpublished media is visible only to its owner or
        // an authorised reviewer (plan §6.2, §9.4).
        $this->authorize('view', $media);

        return new MediaResource($media->load(['artists', 'events', 'organisations', 'genres']));
    }
}
