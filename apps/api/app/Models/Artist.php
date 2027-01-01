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
use Illuminate\Database\Eloquent\Relations\HasMany;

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
            ->withPivot(['contribution_role', 'role_label', 'display_order'])
            ->orderByPivot('display_order');
    }

    public function events(): BelongsToMany
    {
        return $this->belongsToMany(Event::class, 'event_artists')
            ->withPivot(['role', 'role_label', 'display_order'])
            ->orderByPivot('display_order');
    }

    /** Church teams this person serves on, ordered (hierarchy). */
    public function organisations(): BelongsToMany
    {
        return $this->belongsToMany(Organisation::class, 'organisation_artists')
            ->withPivot(['role', 'role_label', 'display_order'])
            ->orderByPivot('display_order');
    }

    public function images(): HasMany
    {
        return $this->hasMany(EntityImage::class, 'imageable_id')->where('imageable_type', 'artist')->orderBy('sequence');
    }
}
