<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CreateUploadRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            'idempotency_key' => ['required', 'string', 'max:128'],
            'type' => ['required', 'in:audio,video'],
            'original_filename' => ['required', 'string', 'max:255'],
            'mime' => ['required', 'string', 'max:120', Rule::in(config('uploads.allowed_mime_types'))],
            'size' => ['required', 'integer', 'min:1', 'max:'.config('uploads.max_file_size_bytes')],
            'checksum' => ['sometimes', 'nullable', 'string', 'size:64'],
        ];
    }
}
