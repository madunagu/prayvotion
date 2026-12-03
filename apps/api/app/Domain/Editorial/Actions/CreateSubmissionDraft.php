<?php

declare(strict_types=1);

namespace App\Domain\Editorial\Actions;

use App\Domain\Editorial\Services\EditorialStateMachine;
use App\Enums\EditorialState;
use App\Enums\MetadataProvenance;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\MetadataExtraction;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * Creates an editable draft from processed media. Provenance is preserved: raw
 * ffprobe/machine values and user-confirmed values are stored separately. A
 * revision creates a NEW version rather than mutating an existing record.
 */
final class CreateSubmissionDraft
{
    public function __construct(private readonly EditorialStateMachine $machine) {}

    /** @param array<string, mixed> $extracted */
    public function execute(
        Media $media,
        string $ownerId,
        array $extracted = [],
        array $machineSuggestions = [],
        ?string $uploadId = null,
    ): MediaSubmission {
        $existing = MediaSubmission::query()->where('media_id', $media->getKey())->latest()->first();

        if ($existing !== null && $existing->editorial_status === EditorialState::NeedsRevision) {
            $this->machine->assertTransition($existing->editorial_status, EditorialState::ReadyForSubmission);

            return $existing; // Revision: uploader edits same record, resubmits without re-upload.
        }

        if ($existing !== null && in_array($existing->editorial_status, [
            EditorialState::PendingApproval,
            EditorialState::Approved,
        ], true)) {
            throw new RuntimeException('A submission already exists for this media.');
        }

        return DB::transaction(function () use ($media, $ownerId, $extracted, $machineSuggestions, $uploadId): MediaSubmission {
            $version = (int) (MediaSubmission::query()->where('media_id', $media->getKey())->max('version_number') ?? 0) + 1;

            $submission = MediaSubmission::query()->create([
                'media_id' => $media->getKey(),
                'upload_id' => $uploadId,
                'owner_id' => $ownerId,
                'editorial_status' => EditorialState::Draft,
                'version_number' => $version,
                'metadata_snapshot' => [
                    'extracted' => $extracted,
                    'machine_suggestions' => $machineSuggestions,
                    'user_confirmed' => [],
                ],
            ]);

            foreach ($extracted as $field => $value) {
                MetadataExtraction::query()->create([
                    'submission_id' => $submission->getKey(),
                    'field' => $field,
                    'extracted_value' => ['value' => $value],
                    'provenance' => MetadataProvenance::Source,
                    'user_confirmed' => false,
                ]);
            }
            foreach ($machineSuggestions as $field => $value) {
                MetadataExtraction::query()->create([
                    'submission_id' => $submission->getKey(),
                    'field' => $field,
                    'extracted_value' => ['value' => $value],
                    'provenance' => MetadataProvenance::MachineSuggestion,
                    'user_confirmed' => false,
                ]);
            }

            return $submission;
        });
    }
}
