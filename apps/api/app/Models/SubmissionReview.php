<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\ReviewDecision;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

/** Append-only review record: never updated after creation. */
class SubmissionReview extends Model
{
    use HasUlids;

    protected $fillable = ['submission_id', 'reviewer_id', 'decision', 'reason', 'request_id'];

    protected $casts = ['decision' => ReviewDecision::class];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
