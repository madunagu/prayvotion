<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class SearchIndexOutbox extends Model
{
    use HasUlids;

    protected $table = 'search_index_outbox';

    protected $fillable = [
        'event_type', 'aggregate_type', 'aggregate_id', 'payload', 'status',
        'attempts', 'last_error', 'available_at', 'processed_at',
    ];

    protected $casts = [
        'payload' => 'array',
        'attempts' => 'integer',
        'available_at' => 'datetime',
        'processed_at' => 'datetime',
    ];
}
