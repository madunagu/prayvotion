<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\EventFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Event extends Model
{
    use HasAliases;

    /** @use HasFactory<EventFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = ['name', 'description', 'starts_at', 'ends_at', 'venue_id'];

    protected $casts = [
        'starts_at' => 'datetime',
        'ends_at' => 'datetime',
    ];

    public function media(): BelongsToMany
    {
        return $this->belongsToMany(Media::class, 'media_events')->withPivot('role');
    }

    public function artists(): BelongsToMany
    {
        return $this->belongsToMany(Artist::class, 'event_artists')->withPivot('role');
    }

    public function organisations(): BelongsToMany
    {
        return $this->belongsToMany(Organisation::class, 'event_organisations')->withPivot('role');
    }

    public function venue(): BelongsTo
    {
        return $this->belongsTo(Venue::class);
    }
}
