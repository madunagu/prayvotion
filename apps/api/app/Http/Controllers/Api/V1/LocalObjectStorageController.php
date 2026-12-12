<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Uploads\Adapters\LocalObjectStorageAdapter;
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/** Signed local object endpoints used by LocalObjectStorageAdapter in development. */
class LocalObjectStorageController extends Controller
{
    public function __construct(private readonly LocalObjectStorageAdapter $storage) {}

    public function storePart(Request $request): Response
    {
        $this->assertSignature($request, 'PUT');

        $uploadId = (string) $request->query('upload_id', '');
        $part = (int) $request->query('part', 0);
        $etag = $this->storage->storePart($uploadId, $part, (string) $request->getContent());

        return response('', 200, ['ETag' => $etag]);
    }

    public function download(Request $request): BinaryFileResponse
    {
        $this->assertSignature($request, 'GET');
        $key = (string) $request->query('key', '');
        $path = $this->storage->objectFilePath($key);

        abort_unless(is_file($path), 404);

        return response()->file($path);
    }

    private function assertSignature(Request $request, string $method): void
    {
        $valid = $this->storage->verifySignature(
            $method,
            (string) $request->query('key', ''),
            (string) $request->query('upload_id', ''),
            (int) $request->query('part', 0),
            (int) $request->query('expires', 0),
            (string) $request->query('signature', ''),
        );

        abort_unless($valid, 403);
    }
}
