<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class PlaybackHistory extends Model
{
    use HasUlids;

    protected $table = 'playback_history';

    protected $fillable = ['user_id', 'media_id', 'played_at', 'position_ms', 'completed', 'source'];

    protected $casts = [
        'played_at' => 'datetime',
        'position_ms' => 'integer',
        'completed' => 'boolean',
    ];
}
