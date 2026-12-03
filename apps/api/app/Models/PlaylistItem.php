<?php

declare(strict_types=1);

namespace App\Models;

use Database\Factories\PlaylistItemFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class PlaylistItem extends Model
{
    /** @use HasFactory<PlaylistItemFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = ['playlist_id', 'media_id', 'position', 'added_by'];

    protected $casts = ['position' => 'integer'];
}
