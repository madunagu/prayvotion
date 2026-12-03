<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\ArtistFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Artist extends Model
{
    use HasAliases;

    /** @use HasFactory<ArtistFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = ['name', 'description'];

    public function media(): BelongsToMany
    {
        return $this->belongsToMany(Media::class, 'media_artists')
            ->withPivot(['contribution_role', 'display_order']);
    }

    public function events(): BelongsToMany
    {
        return $this->belongsToMany(Event::class, 'event_artists')->withPivot('role');
    }
}
