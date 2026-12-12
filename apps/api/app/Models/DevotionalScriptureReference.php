<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DevotionalScriptureReference extends Model
{
    use HasUlids;

    protected $fillable = [
        'devotional_id', 'scripture_reference_id', 'prayer_point_id', 'relation', 'context',
    ];

    public function scripture(): BelongsTo
    {
        return $this->belongsTo(ScriptureReference::class, 'scripture_reference_id');
    }

    public function devotional(): BelongsTo
    {
        return $this->belongsTo(Devotional::class);
    }

    public function prayerPoint(): BelongsTo
    {
        return $this->belongsTo(DevotionalPrayerPoint::class, 'prayer_point_id');

    }
}
