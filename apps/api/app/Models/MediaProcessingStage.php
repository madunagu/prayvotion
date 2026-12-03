<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\ProcessingStage as StageEnum;
use App\Enums\ProcessingState;
use Database\Factories\MediaProcessingStageFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class MediaProcessingStage extends Model
{
    /** @use HasFactory<MediaProcessingStageFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'media_id', 'upload_id', 'stage', 'state', 'attempt', 'idempotency_key',
        'correlation_id', 'worker_version', 'progress', 'queued_at', 'started_at',
        'finished_at', 'error_category', 'error_detail', 'output',
    ];

    protected $casts = [
        'stage' => StageEnum::class,
        'state' => ProcessingState::class,
        'attempt' => 'integer',
        'progress' => 'integer',
        'queued_at' => 'datetime',
        'started_at' => 'datetime',
        'finished_at' => 'datetime',
        'output' => 'array',
    ];
}
