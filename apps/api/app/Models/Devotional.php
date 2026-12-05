<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\PublicationStatus;
use Database\Factories\DevotionalFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Devotional extends Model
{
    /** @use HasFactory<DevotionalFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'author_id', 'title', 'summary', 'body', 'image_object_key', 'image_url',
        'publication_status', 'published_at',
    ];

    protected $casts = [
        'publication_status' => PublicationStatus::class,
        'published_at' => 'datetime',
    ];

    public function prayerPoints(): HasMany
    {
        return $this->hasMany(DevotionalPrayerPoint::class)->orderBy('sequence');
    }

    public function scriptureLinks(): HasMany
    {
        return $this->hasMany(DevotionalScriptureReference::class);
    }

    public function isPublic(): bool
    {
        return $this->publication_status === PublicationStatus::Published;
    }
}
