<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Actions;

use App\Enums\EditorialState;
use App\Enums\MetadataProvenance;
use App\Models\MediaSubmission;
use App\Models\MetadataExtraction;
use App\Models\SubmissionEntityCandidate;
use App\Models\User;
use RuntimeException;

/** Owner edits a draft. Client cannot set approval/publication or processing fields. */
final class UpdateDraft
{
    private const EDITABLE_STATES = [
        EditorialState::Draft,
        EditorialState::AwaitingDetails,
        EditorialState::ReadyForSubmission,
        EditorialState::NeedsRevision,
    ];

    /** @param array<string, mixed> $confirmedFields */
    public function execute(User $user, MediaSubmission $submission, array $confirmedFields, array $entities = [], bool $rightsConfirmed = false, ?string $rightsType = null): MediaSubmission
    {
        if ($submission->owner_id !== $user->getKey()) {
            throw new RuntimeException('Only the uploader may edit this draft.');
        }
        if (! in_array($submission->editorial_status, self::EDITABLE_STATES, true)) {
            throw new RuntimeException('This submission is not editable in its current state.');
        }

        $snapshot = $submission->metadata_snapshot ?? [];
        $snapshot['user_confirmed'] = array_replace($snapshot['user_confirmed'] ?? [], $confirmedFields);

        $submission->update([
            'metadata_snapshot' => $snapshot,
            'rights_confirmed' => $rightsConfirmed || $submission->rights_confirmed,
            'rights_type' => $rightsType ?? $submission->rights_type,
            'editorial_status' => EditorialState::ReadyForSubmission,
        ]);

        foreach ($confirmedFields as $field => $value) {
            MetadataExtraction::query()->create([
                'submission_id' => $submission->getKey(),
                'field' => $field,
                'extracted_value' => ['value' => $value],
                'provenance' => MetadataProvenance::UserConfirmed,
                'user_confirmed' => true,
            ]);
        }

        // A save redefines the confirmed hierarchy: previously confirmed
        // candidates not in this payload return to 'suggested'.
        $confirmedKeys = [];
        foreach ($entities as $index => $entity) {
            $role = $entity['role'] ?? $entity['contribution_role'] ?? null;
            $candidate = SubmissionEntityCandidate::query()->updateOrCreate([
                'submission_id' => $submission->getKey(),
                'entity_type' => $entity['entity_type'],
                'entity_id' => $entity['entity_id'] ?? null,
                'suggested_name' => $entity['suggested_name'],
            ], [
                'confidence' => $entity['confidence'] ?? null,
                'provenance' => $entity['provenance'] ?? null,
                'role' => $role,
                'role_label' => $entity['role_label'] ?? null,
                'display_order' => (int) ($entity['display_order'] ?? $index),
                'status' => 'confirmed',
            ]);
            $confirmedKeys[] = $candidate->getKey();
        }
        if ($confirmedKeys !== []) {
            SubmissionEntityCandidate::query()
                ->where('submission_id', $submission->getKey())
                ->where('status', 'confirmed')
                ->whereNotIn('id', $confirmedKeys)
                ->update(['status' => 'suggested']);
        }

        return $submission->fresh();
    }
}
