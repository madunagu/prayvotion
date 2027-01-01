<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\EventFactory;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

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
        return $this->belongsToMany(Artist::class, 'event_artists')
            ->withPivot(['role', 'role_label', 'display_order'])
            ->orderByPivot('display_order');
    }

    public function organisations(): BelongsToMany
    {
        return $this->belongsToMany(Organisation::class, 'event_organisations')->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order');
    }

    public function venue(): BelongsTo
    {
        return $this->belongsTo(Venue::class);
    }

    public function attendees(): HasMany
    {
        return $this->hasMany(EventAttendee::class);
    }

    public function isAttending(?string $userId): bool
    {
        if ($userId === null) {
            return false;
        }

        return $this->attendees()->where('user_id', $userId)->exists();
    }

    public function attendeeCount(): int
    {
        return $this->attendees()->count();
    }

    /** @return list<string> */
    public function categorySlugs(): array
    {
        $links = Categorizable::query()
            ->where('categorizable_type', 'event')
            ->where('categorizable_id', $this->getKey())
            ->pluck('category_id');

        return Category::query()->whereIn('id', $links)->pluck('slug')->values()->all();
    }

    public function comments(): HasMany
    {
        return $this->hasMany(Comment::class, 'commentable_id')
            ->where('commentable_type', 'event');
    }

    /** @return Collection<int, Category> */
    public function categories(): Collection
    {
        $ids = Categorizable::query()
            ->where('categorizable_type', 'event')
            ->where('categorizable_id', $this->getKey())
            ->pluck('category_id');

        return Category::query()->whereIn('id', $ids)->orderBy('name')->get();
    }

    public function images(): HasMany
    {
        return $this->hasMany(EntityImage::class, 'imageable_id')->where('imageable_type', 'event')->orderBy('sequence');
    }
}
