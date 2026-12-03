<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Editorial\Actions\CreateSubmissionDraft;
use App\Domain\Editorial\Actions\SubmitForReview;
use App\Domain\Editorial\Actions\UpdateDraft;
use App\Domain\Editorial\Actions\WithdrawSubmission;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\UpdateSubmissionRequest;
use App\Http\Resources\Api\V1\SubmissionResource;
use App\Models\Media;
use App\Models\MediaSubmission;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use RuntimeException;

class SubmissionController extends Controller
{
    public function __construct(
        private readonly CreateSubmissionDraft $createDraft,
        private readonly UpdateDraft $updateDraft,
        private readonly SubmitForReview $submit,
        private readonly WithdrawSubmission $withdraw,
    ) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $submissions = MediaSubmission::query()
            ->where('owner_id', $request->user()->getKey())
            ->with('entityCandidates')
            ->withCount('reviews')
            ->latest()
            ->paginate(15);

        return SubmissionResource::collection($submissions);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'media_id' => ['required', 'ulid', 'exists:media,id'],
            'extracted' => ['sometimes', 'array'],
            'machine_suggestions' => ['sometimes', 'array'],
        ]);

        $media = Media::findOrFail($data['media_id']);
        $this->authorize('view', $media);

        $submission = $this->createDraft->execute(
            $media,
            $request->user()->getKey(),
            $data['extracted'] ?? [],
            $data['machine_suggestions'] ?? [],
        );

        return (new SubmissionResource($submission->load('entityCandidates')))
            ->response()
            ->setStatusCode(201);
    }

    public function show(Request $request, MediaSubmission $submission): SubmissionResource
    {
        $this->authorize('view', $submission);

        return new SubmissionResource($submission->load('entityCandidates', 'reviews')->loadCount('reviews'));
    }

    public function update(UpdateSubmissionRequest $request, MediaSubmission $submission): SubmissionResource
    {
        $this->authorize('update', $submission);

        $updated = $this->updateDraft->execute(
            $request->user(),
            $submission,
            $request->validated('confirmed') ?? [],
            $request->validated('entities') ?? [],
            (bool) $request->validated('rights_confirmed'),
            $request->validated('rights_type'),
        );

        return new SubmissionResource($updated->load('entityCandidates'));
    }

    public function submit(Request $request, MediaSubmission $submission): SubmissionResource
    {
        $this->authorize('submit', $submission);

        try {
            return new SubmissionResource($this->submit->execute($request->user(), $submission));
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }

    public function withdraw(Request $request, MediaSubmission $submission): SubmissionResource
    {
        $this->authorize('submit', $submission);

        try {
            return new SubmissionResource($this->withdraw->execute($request->user(), $submission));
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }
}
