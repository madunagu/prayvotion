<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class SubmissionRevisionRequest extends Model
{
    use HasUlids;

    protected $fillable = ['submission_id', 'requested_by', 'reason', 'resolved_at'];

    protected $casts = ['resolved_at' => 'datetime'];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
