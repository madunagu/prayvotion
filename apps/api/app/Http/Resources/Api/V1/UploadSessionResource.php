<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Models\UploadSession;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin UploadSession */
class UploadSessionResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->getKey(),
            'state' => $this->state->value,
            'intended_media_type' => $this->intended_media_type,
            'original_filename' => $this->original_filename,
            'declared_size' => $this->declared_size,
            'part_size' => $this->part_size,
            'total_parts' => $this->total_parts,
            'object_key' => $this->object_key,
            'expires_at' => $this->expires_at->toISOString(),
            'completed_at' => $this->completed_at?->toISOString(),
            'failure_code' => $this->failure_code,
            'failure_message' => $this->failure_message,
        ];
    }
}
