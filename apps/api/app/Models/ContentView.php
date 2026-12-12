<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class ContentView extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'viewable_type', 'viewable_id', 'viewed_at'];

    protected $casts = [
        'viewed_at' => 'datetime',
    ];

    public const CREATED_AT = null;

    public const UPDATED_AT = null;
}
