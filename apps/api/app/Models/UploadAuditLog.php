<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class UploadAuditLog extends Model
{
    use HasUlids;

    protected $fillable = ['upload_id', 'actor_id', 'action', 'context', 'request_id'];

    protected $casts = ['context' => 'array'];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
