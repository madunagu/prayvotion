<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Domain\Editorial\Actions\ReviewSubmission;
use App\Enums\EditorialState;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ReviewDecisionRequest;
use App\Http\Resources\Api\V1\SubmissionResource;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\MediaSubmission;
use App\Models\SubmissionReview;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use RuntimeException;

class ReviewController extends Controller
{
    public function __construct(private readonly ReviewSubmission $review) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        if (! $request->user()->hasPermissionTo('review.submissions')) {
            abort(403);
        }

        $queue = MediaSubmission::query()
            ->where('editorial_status', EditorialState::PendingApproval)
            ->with('entityCandidates', 'reviews')
            ->withCount('reviews')
            ->latest('submitted_at')
            ->paginate(15);

        return SubmissionResource::collection($queue);
    }

    public function show(MediaSubmission $submission): JsonResponse
    {
        $this->authorize('review', $submission);

        /** @var Media $media */
        $media = $submission->media;
        /** @var Collection<int, SubmissionReview> $reviews */
        $reviews = $submission->reviews;
        /** @var MediaAsset|null $original */
        $original = $media->mediaAssets()->first();

        return response()->json(['data' => [
            'submission' => new SubmissionResource($submission->load('entityCandidates', 'reviews', 'metadataExtractions')),
            'technical' => [
                'original_filename' => $original?->object_key,
                'probe' => $original?->metadata,
                'rendition_count' => $media->mediaAssets()->count(),
                'transcript_version' => $media->transcripts()->where('is_current', true)->value('version_number'),
            ],
            'uploader' => ['id' => $submission->owner_id],
            'previous_reviews' => $reviews->map(fn ($review): array => [
                'decision' => $review->decision->value,
                'reason' => $review->reason,
                'reviewed_at' => $review->created_at?->toISOString(),
            ]),
        ]]);
    }

    public function approve(Request $request, MediaSubmission $submission): SubmissionResource
    {
        try {
            return new SubmissionResource($this->review->approve($request->user(), $submission));
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }

    public function reject(ReviewDecisionRequest $request, MediaSubmission $submission): SubmissionResource
    {
        try {
            return new SubmissionResource($this->review->reject($request->user(), $submission, $request->validated('reason')));
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }

    public function requestRevision(ReviewDecisionRequest $request, MediaSubmission $submission): SubmissionResource
    {
        try {
            return new SubmissionResource($this->review->requestRevision($request->user(), $submission, $request->validated('reason')));
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }
}
