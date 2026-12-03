<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class DownloadEntitlement extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'media_id', 'status', 'granted_at', 'expires_at'];

    protected $casts = [
        'granted_at' => 'datetime',
        'expires_at' => 'datetime',
    ];
}
