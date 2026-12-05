<?php

declare(strict_types=1);

namespace App\Models;

use Database\Factories\PostImageFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class PostImage extends Model
{
    /** @use HasFactory<PostImageFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'post_id', 'sequence', 'image_object_key', 'image_url', 'caption', 'alt_text',
    ];

    protected $casts = ['sequence' => 'integer'];
}
