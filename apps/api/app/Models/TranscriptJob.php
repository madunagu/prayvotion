<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class TranscriptJob extends Model
{
    use HasUlids;

    protected $fillable = [
        'media_id', 'source_asset_id', 'model_name', 'configuration', 'status',
        'progress', 'attempts', 'started_at', 'completed_at', 'error_code',
        'error_detail', 'correlation_id',
    ];

    protected $casts = [
        'configuration' => 'array',
        'progress' => 'integer',
        'attempts' => 'integer',
        'started_at' => 'datetime',
        'completed_at' => 'datetime',
    ];
}
