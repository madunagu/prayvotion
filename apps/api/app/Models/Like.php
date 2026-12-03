<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class Like extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'media_id'];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
