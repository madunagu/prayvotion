<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Models\MediaSubmission;
use App\Models\SubmissionEntityCandidate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Collection;

/** @mixin MediaSubmission */
class SubmissionResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->getKey(),
            'media_id' => $this->media_id,
            'editorial_status' => $this->editorial_status->value,
            'version_number' => $this->version_number,
            'metadata' => [
                'extracted' => $this->metadata_snapshot['extracted'] ?? [],
                'machine_suggestions' => $this->metadata_snapshot['machine_suggestions'] ?? [],
                'user_confirmed' => $this->metadata_snapshot['user_confirmed'] ?? [],
            ],
            'rights' => [
                'confirmed' => $this->rights_confirmed,
                'type' => $this->rights_type,
            ],
            'is_publicly_visible' => $this->isPubliclyVisible(),
            'submitted_at' => $this->submitted_at?->toISOString(),
            'reviewed_at' => $this->reviewed_at?->toISOString(),
            'rejection_reason' => $this->rejection_reason,
            'review_count' => $this->whenCounted('reviews'),
            'entity_candidates' => $this->whenLoaded('entityCandidates', function (): Collection {
                /** @var \Illuminate\Database\Eloquent\Collection<int, SubmissionEntityCandidate> $candidates */
                $candidates = $this->entityCandidates;

                return $candidates->map(fn ($candidate): array => [
                    'entity_type' => $candidate->entity_type,
                    'entity_id' => $candidate->entity_id,
                    'suggested_name' => $candidate->suggested_name,
                    'role' => $candidate->role,
                    'role_label' => $candidate->role_label,
                    'display_order' => $candidate->display_order,
                    'status' => $candidate->status,
                ]);
            }),
        ];
    }
}
