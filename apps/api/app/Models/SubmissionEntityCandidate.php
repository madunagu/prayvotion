<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class SubmissionEntityCandidate extends Model
{
    use HasUlids;

    protected $fillable = [
        'submission_id', 'entity_type', 'entity_id', 'role', 'role_label', 'display_order', 'suggested_name', 'confidence',
        'provenance', 'status',
    ];

    protected $casts = ['confidence' => 'float', 'display_order' => 'integer'];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
