<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class UpdateSubmissionRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            'confirmed' => ['sometimes', 'array'],
            'entities' => ['sometimes', 'array'],
            'entities.*.entity_type' => ['required_with:entities', 'string', 'max:40'],
            'entities.*.entity_id' => ['nullable', 'string', 'max:26'],
            'entities.*.suggested_name' => ['required_with:entities', 'string', 'max:255'],
            'entities.*.role' => ['nullable', 'string', 'max:60'],
            'entities.*.contribution_role' => ['nullable', 'string', 'max:60'],
            'entities.*.role_label' => ['nullable', 'string', 'max:120'],
            'entities.*.display_order' => ['nullable', 'integer', 'min:0'],
            'rights_confirmed' => ['sometimes', 'boolean'],
            'rights_type' => ['sometimes', 'nullable', 'string', 'max:60'],
        ];
    }
}
