<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Media\Jobs\ProcessUploadedMediaJob;
use App\Domain\Uploads\Actions\CancelUpload;
use App\Domain\Uploads\Actions\CompleteUpload;
use App\Domain\Uploads\Actions\CreateUploadSession;
use App\Domain\Uploads\Actions\PrivatePreview;
use App\Domain\Uploads\Actions\ReconcileUploadState;
use App\Domain\Uploads\Actions\SignUploadParts;
use App\Enums\UploadState;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CompleteUploadRequest;
use App\Http\Requests\Api\V1\CreateUploadRequest;
use App\Http\Resources\Api\V1\UploadSessionResource;
use App\Models\UploadSession;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class UploadController extends Controller
{
    public function __construct(
        private readonly CreateUploadSession $createSession,
        private readonly SignUploadParts $signParts,
        private readonly ReconcileUploadState $reconcile,
        private readonly CompleteUpload $complete,
        private readonly CancelUpload $cancel,
        private readonly PrivatePreview $preview,
    ) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $sessions = $request->user()->uploadSessions()->latest()->paginate(15);

        return UploadSessionResource::collection($sessions);
    }

    public function store(CreateUploadRequest $request): JsonResponse
    {
        $data = $request->validated();
        $session = $this->createSession->execute($request->user(), [
            'idempotency_key' => $data['idempotency_key'],
            'type' => $data['type'],
            'original_filename' => $data['original_filename'],
            'mime' => $data['mime'],
            'size' => (int) $data['size'],
            'checksum' => $data['checksum'] ?? null,
        ]);

        return (new UploadSessionResource($session))
            ->response()
            ->setStatusCode(201);
    }

    public function show(Request $request, UploadSession $upload): UploadSessionResource
    {
        $this->assertOwner($request, $upload);

        return new UploadSessionResource($upload);
    }

    public function state(Request $request, UploadSession $upload): JsonResponse
    {
        $this->assertOwner($request, $upload);

        return response()->json(['data' => $this->reconcile->execute($upload)]);
    }

    public function sign(Request $request, UploadSession $upload): JsonResponse
    {
        $data = $request->validate([
            'from_part' => ['sometimes', 'integer', 'min:1'],
            'count' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        $urls = $this->signParts->execute(
            $request->user(),
            $upload,
            (int) ($data['from_part'] ?? 1),
            (int) ($data['count'] ?? 1),
        );

        return response()->json(['data' => [
            'part_urls' => $urls,
            'expires_in' => (int) config('uploads.presigned_url_ttl_seconds'),
        ]]);
    }

    public function complete(CompleteUploadRequest $request, UploadSession $upload): UploadSessionResource
    {
        $session = $this->complete->execute(
            $request->user(),
            $upload,
            $request->validated('parts'),
        );

        return new UploadSessionResource($session);
    }

    /**
     * (Re)run the processing pipeline for a completed upload. Idempotent:
     * succeeded stages are skipped. Owner-only; dispatches the same job the
     * completion hook uses, so it works on sync and Redis queues alike.
     */
    public function process(Request $request, UploadSession $upload): JsonResponse
    {
        $this->assertOwner($request, $upload);

        if ($upload->state !== UploadState::Completed) {
            abort(422, 'Upload must be completed before processing.');
        }

        ProcessUploadedMediaJob::dispatchSync($upload->getKey());

        return response()->json(['data' => ['dispatched' => true, 'upload_id' => $upload->getKey()]]);
    }

    public function destroy(Request $request, UploadSession $upload): JsonResponse
    {
        $session = $this->cancel->execute($request->user(), $upload);

        return response()->json(['data' => new UploadSessionResource($session)]);
    }

    public function preview(Request $request, UploadSession $upload): JsonResponse
    {
        $this->assertOwner($request, $upload);
        $reviewer = $request->user()->hasPermissionTo('review.submissions');

        return response()->json(['data' => [
            'url' => $this->preview->execute($request->user(), $upload, $reviewer),
            'expires_in' => (int) config('uploads.presigned_url_ttl_seconds'),
        ]]);
    }

    private function assertOwner(Request $request, UploadSession $upload): void
    {
        if ($upload->owner_id !== $request->user()->getKey()
            && ! $request->user()->hasPermissionTo('review.submissions')) {
            abort(404);
        }
    }
}
