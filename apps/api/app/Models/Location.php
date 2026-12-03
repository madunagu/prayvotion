<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\LocationFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Location extends Model
{
    use HasAliases;

    /** @use HasFactory<LocationFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = [
        'name',
        'parent_id',
        'latitude',
        'longitude',
        'coordinates_precision',
        'coordinates_source',
    ];

    public function parent(): BelongsTo
    {
        return $this->belongsTo(self::class, 'parent_id');
    }

    public function children(): HasMany
    {
        return $this->hasMany(self::class, 'parent_id');
    }

    public function venues(): HasMany
    {
        return $this->hasMany(Venue::class);
    }
}
