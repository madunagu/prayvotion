<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\AlbumFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Album extends Model
{
    use HasAliases;

    /** @use HasFactory<AlbumFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = ['title', 'description', 'released_at'];

    protected $casts = ['released_at' => 'datetime'];

    public function media(): BelongsToMany
    {
        return $this->belongsToMany(Media::class, 'album_media')
            ->withPivot(['disc_number', 'track_number']);
    }
}
