<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\MediaResource;
use App\Models\Media;

class MediaController extends Controller
{
    public function show(Media $media): MediaResource
    {
        // Enforced server-side: unpublished media is visible only to its owner or
        // an authorised reviewer (plan §6.2, §9.4).
        $this->authorize('view', $media);

        return new MediaResource($media->load(['artists', 'events', 'organisations', 'genres']));
    }
}
