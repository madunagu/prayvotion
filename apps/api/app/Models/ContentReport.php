<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class ContentReport extends Model
{
    use HasUlids;

    protected $fillable = [
        'reporter_id', 'target_type', 'target_id', 'reason', 'detail', 'status',
        'resolved_by', 'resolved_at',
    ];

    protected $casts = ['resolved_at' => 'datetime'];
}
