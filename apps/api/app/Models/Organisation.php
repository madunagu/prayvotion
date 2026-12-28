<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\OrganisationFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Organisation extends Model
{
    use HasAliases;

    /** @use HasFactory<OrganisationFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = ['name', 'description'];

    public function media(): BelongsToMany
    {
        return $this->belongsToMany(Media::class, 'media_organisations')->withPivot('role');
    }

    /** Ordered, labelled church team (hierarchy). */
    public function artists(): BelongsToMany
    {
        return $this->belongsToMany(Artist::class, 'organisation_artists')
            ->withPivot(['role', 'role_label', 'display_order'])
            ->orderByPivot('display_order');
    }

    public function events(): BelongsToMany
    {
        return $this->belongsToMany(Event::class, 'event_organisations')->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order');
    }
}
