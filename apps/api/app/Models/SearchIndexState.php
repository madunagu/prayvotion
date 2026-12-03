<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class SearchIndexState extends Model
{
    use HasUlids;

    protected $fillable = [
        'index_name', 'active_index', 'last_outbox_id', 'document_count', 'last_reconciled_at',
    ];

    protected $casts = ['last_reconciled_at' => 'datetime'];
}
