<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class SearchRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            'q' => ['required', 'string', 'min:2', 'max:'.config('search.max_query_length', 200)],
            'scope' => ['sometimes', Rule::in(['all', 'media', 'lyrics'])],
            'language' => ['sometimes', 'string', 'size:2'],
            'segment_type' => ['sometimes', Rule::in(['speech', 'sung_lyric', 'unknown'])],
            'media_id' => ['sometimes', 'ulid'],
            'limit' => ['sometimes', 'integer', 'min:1', 'max:'.config('search.max_results', 50)],
        ];
    }
}
