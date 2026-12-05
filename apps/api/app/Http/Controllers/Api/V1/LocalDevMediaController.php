<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\Response;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * Development-only local media streaming for user-provided sample audio.
 * Disabled by default; requires a shared token; supports HTTP range via BinaryFileResponse.
 */
class LocalDevMediaController extends Controller
{
    public function __invoke(string $token): BinaryFileResponse|Response
    {
        if (! config('dev_media.enabled', false)) {
            abort(404);
        }
        $expected = (string) config('dev_media.token', '');
        if ($expected === '' || ! hash_equals($expected, $token)) {
            abort(404);
        }

        $path = (string) config('dev_media.path', '');
        if ($path === '' || ! is_file($path)) {
            abort(404);
        }

        return response()->file($path, [
            'Content-Type' => 'audio/mpeg',
            'Cache-Control' => 'no-store',
        ]);
    }
}
