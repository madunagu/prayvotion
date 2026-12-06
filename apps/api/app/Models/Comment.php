<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\CommentableType;
use Database\Factories\CommentFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class Comment extends Model
{
    /** @use HasFactory<CommentFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'user_id', 'commentable_type', 'commentable_id', 'parent_id', 'body',
        'status', 'hidden_reason', 'moderated_by', 'moderated_at',
    ];

    protected $casts = [
        'commentable_type' => CommentableType::class,
        'moderated_at' => 'datetime',
    ];

    public function commentable(): MorphTo
    {
        return $this->morphTo(null, 'commentable_type', 'commentable_id');
    }

    public function author(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function replies(): HasMany
    {
        return $this->hasMany(self::class, 'parent_id')->where('status', 'visible');
    }

    public function isVisible(): bool
    {
        return $this->status === 'visible';
    }
}
