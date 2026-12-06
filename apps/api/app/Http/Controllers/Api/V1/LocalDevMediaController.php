<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\DevMedia\Services\LocalDevMediaCatalog;
use App\Http\Controllers\Controller;
use Illuminate\Http\Response;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * Development-only local media streaming for user-provided sample audio.
 * Disabled by default; per-track HMAC token; supports HTTP range.
 */
class LocalDevMediaController extends Controller
{
    public function __construct(private readonly LocalDevMediaCatalog $catalog) {}

    public function __invoke(string $token): BinaryFileResponse|Response
    {
        if (! config('dev_media.enabled', false)) {
            abort(404);
        }
        $track = $this->catalog->findByToken($token);
        if ($track === null || ! is_file($track['path'])) {
            abort(404);
        }

        return response()->file((string) $track['path'], [
            'Content-Type' => 'audio/mpeg',
            'Cache-Control' => 'no-store',
        ]);
    }
}
