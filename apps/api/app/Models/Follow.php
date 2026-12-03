<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class Follow extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'followable_type', 'followable_id'];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;
}
