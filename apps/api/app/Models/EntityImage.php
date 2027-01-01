<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class EntityImage extends Model
{
    use HasUlids;

    protected $fillable = ['imageable_type', 'imageable_id', 'image_url', 'caption', 'sequence'];

    protected $casts = ['sequence' => 'integer'];
}
