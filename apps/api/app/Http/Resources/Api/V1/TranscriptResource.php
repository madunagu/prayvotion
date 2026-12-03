<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Models\Transcript;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Transcript */
class TranscriptResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->getKey(),
            'media_id' => $this->media_id,
            'language' => $this->language,
            'source_type' => $this->source_type->value,
            'is_machine_generated' => $this->isMachineGenerated(),
            'status' => $this->status->value,
            'version_number' => $this->version_number,
            'model_name' => $this->model_name,
            'model_version' => $this->model_version,
            'verified_at' => $this->verified_at?->toISOString(),
        ];
    }
}
