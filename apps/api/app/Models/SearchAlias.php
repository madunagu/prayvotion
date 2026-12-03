<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

class SearchAlias extends Model
{
    use HasUlids;

    protected $fillable = [
        'canonical_term', 'variant', 'language', 'category', 'provenance', 'review_status',
    ];
}
