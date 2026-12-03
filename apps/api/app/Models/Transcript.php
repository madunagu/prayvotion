<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\TranscriptSourceType;
use App\Enums\TranscriptStatus;
use Database\Factories\TranscriptFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Transcript extends Model
{
    /** @use HasFactory<TranscriptFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'media_id', 'language', 'source_type', 'model_name', 'model_version', 'status',
        'version_number', 'is_current', 'created_by', 'verified_at',
        'source_transcript_id', 'configuration',
    ];

    protected $casts = [
        'source_type' => TranscriptSourceType::class,
        'status' => TranscriptStatus::class,
        'version_number' => 'integer',
        'is_current' => 'boolean',
        'verified_at' => 'datetime',
        'configuration' => 'array',
    ];

    public function segments(): HasMany
    {
        return $this->hasMany(TranscriptSegment::class)->orderBy('sequence');
    }

    public function media(): BelongsTo
    {
        return $this->belongsTo(Media::class);
    }

    public function isMachineGenerated(): bool
    {
        return $this->source_type === TranscriptSourceType::Machine;
    }
}
