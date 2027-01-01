<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\PublicationStatus;
use Database\Factories\MediaFactory;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Media extends Model
{
    /** @use HasFactory<MediaFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'title',
        'description',
        'media_type',
        'duration_ms',
        'primary_language',
        'publication_status',
        'owner_id',
        'published_at',
    ];

    protected $casts = [
        'duration_ms' => 'integer',
        'publication_status' => PublicationStatus::class,
        'published_at' => 'datetime',
    ];

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    public function artists(): BelongsToMany
    {
        return $this->belongsToMany(Artist::class, 'media_artists')
            ->withPivot(['contribution_role', 'role_label', 'display_order'])
            ->orderByPivot('display_order');
    }

    public function events(): BelongsToMany
    {
        return $this->belongsToMany(Event::class, 'media_events')->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order');
    }

    public function organisations(): BelongsToMany
    {
        return $this->belongsToMany(Organisation::class, 'media_organisations')->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order');
    }

    public function genres(): BelongsToMany
    {
        return $this->belongsToMany(Genre::class, 'media_genres')->withPivot(['role', 'role_label', 'display_order'])->orderByPivot('display_order');
    }

    public function albums(): BelongsToMany
    {
        return $this->belongsToMany(Album::class, 'album_media')
            ->withPivot(['disc_number', 'track_number']);
    }

    public function mediaAssets(): HasMany
    {
        return $this->hasMany(MediaAsset::class);
    }

    public function transcripts(): HasMany
    {
        return $this->hasMany(Transcript::class);
    }

    public function processingStages(): HasMany
    {
        return $this->hasMany(MediaProcessingStage::class);
    }

    public function isPublic(): bool
    {
        return $this->publication_status === PublicationStatus::Published;
    }

    /** @param Builder<self> $query */
    public function scopePublished(Builder $query): void
    {
        $query->where('publication_status', PublicationStatus::Published->value);
    }

    /** @return list<string> */
    public function categorySlugs(): array
    {
        $links = Categorizable::query()
            ->where('categorizable_type', 'media')
            ->where('categorizable_id', $this->getKey())
            ->pluck('category_id');

        return Category::query()->whereIn('id', $links)->pluck('slug')->values()->all();
    }

    public function comments(): HasMany
    {
        return $this->hasMany(Comment::class, 'commentable_id')
            ->where('commentable_type', 'media');
    }

    /** @return Collection<int, Category> */
    public function categories(): Collection
    {
        $ids = Categorizable::query()
            ->where('categorizable_type', 'media')
            ->where('categorizable_id', $this->getKey())
            ->pluck('category_id');

        return Category::query()->whereIn('id', $ids)->orderBy('name')->get();
    }

    public function images(): HasMany
    {
        return $this->hasMany(EntityImage::class, 'imageable_id')->where('imageable_type', 'media')->orderBy('sequence');
    }
}
