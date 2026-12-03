<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TranscriptWord extends Model
{
    use HasUlids;

    protected $fillable = ['segment_id', 'sequence', 'start_ms', 'end_ms', 'text', 'confidence'];

    protected $casts = [
        'sequence' => 'integer',
        'start_ms' => 'integer',
        'end_ms' => 'integer',
        'confidence' => 'float',
    ];

    public function segment(): BelongsTo
    {
        return $this->belongsTo(TranscriptSegment::class);
    }
}
