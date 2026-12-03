<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\MetadataProvenance;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class MetadataExtraction extends Model
{
    use HasUlids;

    protected $fillable = [
        'submission_id', 'field', 'extracted_value', 'confidence', 'provenance',
        'raw_evidence', 'user_confirmed',
    ];

    protected $casts = [
        'extracted_value' => 'array',
        'raw_evidence' => 'array',
        'confidence' => 'float',
        'user_confirmed' => 'boolean',
        'provenance' => MetadataProvenance::class,
    ];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
