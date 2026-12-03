<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\VenueFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Venue extends Model
{
    use HasAliases;

    /** @use HasFactory<VenueFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = ['name', 'address', 'location_id'];

    public function events(): HasMany
    {
        return $this->hasMany(Event::class);
    }

    public function location(): BelongsTo
    {
        return $this->belongsTo(Location::class);
    }
}
