<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class ContentLike extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'likeable_type', 'likeable_id'];

    public const UPDATED_AT = null;
}
