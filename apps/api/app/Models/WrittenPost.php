<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\PublicationStatus;
use Database\Factories\WrittenPostFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class WrittenPost extends Model
{
    /** @use HasFactory<WrittenPostFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'author_id', 'title', 'body', 'excerpt', 'publication_status', 'published_at',
    ];

    protected $casts = [
        'publication_status' => PublicationStatus::class,
        'published_at' => 'datetime',
    ];

    public function images(): HasMany
    {
        return $this->hasMany(PostImage::class, 'post_id')->orderBy('sequence');
    }

    public function isPublic(): bool
    {
        return $this->publication_status === PublicationStatus::Published;
    }
}
