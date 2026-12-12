<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\CommentReactionType;
use Database\Factories\CommentReactionFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class CommentReaction extends Model
{
    /** @use HasFactory<CommentReactionFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = ['comment_id', 'user_id', 'reaction'];

    protected $casts = ['reaction' => CommentReactionType::class];
}
