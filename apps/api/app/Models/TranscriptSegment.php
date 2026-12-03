<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\SegmentType;
use Database\Factories\TranscriptSegmentFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class TranscriptSegment extends Model
{
    /** @use HasFactory<TranscriptSegmentFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'transcript_id', 'media_id', 'sequence', 'start_ms', 'end_ms', 'text',
        'speaker_id', 'confidence', 'segment_type',
    ];

    protected $casts = [
        'sequence' => 'integer',
        'start_ms' => 'integer',
        'end_ms' => 'integer',
        'confidence' => 'float',
        'segment_type' => SegmentType::class,
    ];

    public function transcript(): BelongsTo
    {
        return $this->belongsTo(Transcript::class);
    }

    public function words(): HasMany
    {
        return $this->hasMany(TranscriptWord::class)->orderBy('sequence');
    }
}
