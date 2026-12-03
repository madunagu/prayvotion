<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\HasAliases;
use App\Models\Concerns\HasNormalizedName;
use Database\Factories\ContributorFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Contributor extends Model
{
    use HasAliases;

    /** @use HasFactory<ContributorFactory> */
    use HasFactory;

    use HasNormalizedName;
    use HasUlids;

    protected $fillable = ['name', 'description'];
}
