<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Actions;

use App\Domain\Editorial\Guards\SubmissionReviewGuard;
use App\Domain\Editorial\Services\EditorialStateMachine;
use App\Enums\EditorialState;
use App\Enums\PublicationStatus;
use App\Enums\ReviewDecision;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\SearchIndexOutbox;
use App\Models\SubmissionEntityCandidate;
use App\Models\SubmissionReview;
use App\Models\SubmissionRevisionRequest;
use App\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * Admin review decisions. Authorisation is enforced server-side; the reviewer can
 * never be the uploader. Approval atomically publishes the media and writes a
 * search-index outbox event in the SAME transaction. External indexing failures can
 * never roll back a valid approval.
 */
final class ReviewSubmission
{
    public function __construct(
        private readonly EditorialStateMachine $machine,
        private readonly SubmissionReviewGuard $guard,
    ) {}

    public function approve(User $reviewer, MediaSubmission $submission): MediaSubmission
    {
        $this->authorize($reviewer, $submission);
        $this->machine->assertTransition($submission->editorial_status, EditorialState::Approved);
        $this->assertReadyForPublication($submission);

        $published = DB::transaction(function () use ($reviewer, $submission): MediaSubmission {
            $fresh = MediaSubmission::query()->whereKey($submission->getKey())->lockForUpdate()->firstOrFail();
            if ($fresh->editorial_status === EditorialState::Approved) {
                return $fresh;
            }
            $this->machine->assertTransition($fresh->editorial_status, EditorialState::Approved);

            $now = now();
            $fresh->update([
                'editorial_status' => EditorialState::Approved,
                'reviewed_by' => $reviewer->getKey(),
                'reviewed_at' => $now,
                'published_at' => $now,
                'rejection_reason' => null,
            ]);

            $fresh->media()->update([
                'publication_status' => PublicationStatus::Published,
                'published_at' => $now,
            ]);

            // Apply the uploader-confirmed people hierarchy (ordered, labelled
            // roles) atomically with publication. Candidates without a
            // catalogue id are never auto-created (no silent duplicates).
            $this->applyConfirmedHierarchy($fresh);

            $this->recordDecision($fresh, $reviewer, ReviewDecision::Approve, null);

            /** @var Media $publishedMedia */
            $publishedMedia = $fresh->media;

            // Durable outbox written atomically with the publication state change.
            SearchIndexOutbox::query()->create([
                'event_type' => 'media.published',
                'aggregate_type' => 'media',
                'aggregate_id' => $fresh->media_id,
                'payload' => [
                    'submission_id' => $fresh->getKey(),
                    'transcript_version' => $publishedMedia->transcripts()->where('is_current', true)->value('version_number'),
                ],
                'status' => 'pending',
                'available_at' => $now,
            ]);

            return $fresh->fresh();
        });

        // Phase 8 consumes the outbox asynchronously; indexing lag is expected.
        // Dispatch is intentionally after commit so it cannot roll back approval.
        return $published;
    }

    public function reject(User $reviewer, MediaSubmission $submission, string $reason): MediaSubmission
    {
        $this->authorize($reviewer, $submission);
        $this->machine->assertTransition($submission->editorial_status, EditorialState::Rejected);
        if (trim($reason) === '') {
            throw new RuntimeException('A rejection reason is required.');
        }

        return DB::transaction(function () use ($reviewer, $submission, $reason): MediaSubmission {
            $submission->update([
                'editorial_status' => EditorialState::Rejected,
                'reviewed_by' => $reviewer->getKey(),
                'reviewed_at' => now(),
                'rejection_reason' => $reason,
            ]);
            // Deliberately leave media unpublished — rejection never exposes it.
            $this->recordDecision($submission, $reviewer, ReviewDecision::Reject, $reason);

            return $submission->fresh();
        });
    }

    public function requestRevision(User $reviewer, MediaSubmission $submission, string $reason): MediaSubmission
    {
        $this->authorize($reviewer, $submission);
        $this->machine->assertTransition($submission->editorial_status, EditorialState::NeedsRevision);
        if (trim($reason) === '') {
            throw new RuntimeException('A revision reason is required.');
        }

        return DB::transaction(function () use ($reviewer, $submission, $reason): MediaSubmission {
            $submission->update([
                'editorial_status' => EditorialState::NeedsRevision,
                'reviewed_by' => $reviewer->getKey(),
                'reviewed_at' => now(),
                'rejection_reason' => $reason,
            ]);
            $this->recordDecision($submission, $reviewer, ReviewDecision::RequestRevision, $reason);
            SubmissionRevisionRequest::query()->create([
                'submission_id' => $submission->getKey(),
                'requested_by' => $reviewer->getKey(),
                'reason' => $reason,
            ]);

            return $submission->fresh();
        });
    }

    private function authorize(User $reviewer, MediaSubmission $submission): void
    {
        if (! $reviewer->hasPermissionTo('review.submissions')) {
            throw new RuntimeException('You are not permitted to review submissions.');
        }
        $this->guard->ensureCanReview($reviewer, $submission->owner_id);
    }

    /**
     * Sync confirmed entity candidates onto the published media as an ordered
     * people hierarchy. Position in the confirmed list becomes display_order.
     */
    private function applyConfirmedHierarchy(MediaSubmission $submission): void
    {
        $confirmed = $submission->entityCandidates()
            ->where('status', 'confirmed')
            ->whereNotNull('entity_id')
            ->orderBy('display_order')
            ->orderBy('created_at')
            ->get();

        $artists = [];
        $organisations = [];
        $events = [];
        $index = 0;
        /** @var Collection<int, SubmissionEntityCandidate> $confirmed */
        foreach ($confirmed as $candidate) {
            $pivot = [
                'role' => $candidate->getAttribute('role'),
                'role_label' => $candidate->getAttribute('role_label'),
                'display_order' => (int) ($candidate->getAttribute('display_order') ?? $index),
            ];
            match ($candidate->getAttribute('entity_type')) {
                'artists' => $artists[$candidate->getAttribute('entity_id')] = [
                    'contribution_role' => $pivot['role'],
                    'role_label' => $pivot['role_label'],
                    'display_order' => $pivot['display_order'],
                ],
                'organisations' => $organisations[$candidate->getAttribute('entity_id')] = $pivot,
                'events' => $events[$candidate->getAttribute('entity_id')] = $pivot,
                default => null,
            };
            $index++;
        }

        /** @var Media|null $media */
        $media = $submission->media;
        if ($artists !== [] && $media !== null) {
            $media->artists()->sync($artists);
        }
        if ($organisations !== [] && $media !== null) {
            $media->organisations()->sync($organisations);
        }
        if ($events !== [] && $media !== null) {
            $media->events()->sync($events);
        }
    }

    private function assertReadyForPublication(MediaSubmission $submission): void
    {
        if (! $submission->rights_confirmed) {
            throw new RuntimeException('Rights declaration is missing.');
        }
        $confirmed = $submission->metadata_snapshot['user_confirmed'] ?? [];
        if (empty($confirmed['title'])) {
            throw new RuntimeException('Required metadata is missing.');
        }
    }

    private function recordDecision(MediaSubmission $submission, User $reviewer, ReviewDecision $decision, ?string $reason): void
    {
        SubmissionReview::query()->create([
            'submission_id' => $submission->getKey(),
            'reviewer_id' => $reviewer->getKey(),
            'decision' => $decision,
            'reason' => $reason,
            'request_id' => request()->header('X-Request-Id'),
        ]);
    }
}
