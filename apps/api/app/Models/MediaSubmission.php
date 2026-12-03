<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\EditorialState;
use Database\Factories\MediaSubmissionFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class MediaSubmission extends Model
{
    /** @use HasFactory<MediaSubmissionFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'media_id', 'upload_id', 'owner_id', 'editorial_status', 'version_number',
        'metadata_snapshot', 'rights_confirmed', 'rights_type', 'rights_note',
        'submitted_at', 'reviewed_by', 'reviewed_at', 'rejection_reason', 'published_at',
    ];

    protected $casts = [
        'editorial_status' => EditorialState::class,
        'version_number' => 'integer',
        'metadata_snapshot' => 'array',
        'rights_confirmed' => 'boolean',
        'submitted_at' => 'datetime',
        'reviewed_at' => 'datetime',
        'published_at' => 'datetime',
    ];

    public function reviews(): HasMany
    {
        return $this->hasMany(SubmissionReview::class, 'submission_id')->orderBy('created_at');
    }

    public function revisionRequests(): HasMany
    {
        return $this->hasMany(SubmissionRevisionRequest::class, 'submission_id')->orderBy('created_at');
    }

    public function entityCandidates(): HasMany
    {
        return $this->hasMany(SubmissionEntityCandidate::class, 'submission_id');
    }

    public function metadataExtractions(): HasMany
    {
        return $this->hasMany(MetadataExtraction::class, 'submission_id');
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    public function media(): BelongsTo
    {
        return $this->belongsTo(Media::class);
    }

    public function isPubliclyVisible(): bool
    {
        return $this->editorial_status === EditorialState::Approved && $this->published_at !== null;
    }
}
