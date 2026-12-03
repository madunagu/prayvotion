<?php

declare(strict_types=1);

namespace App\Models;

use App\Domain\Catalogue\Services\NameNormalizer;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class EntityAlias extends Model
{
    use HasUlids;

    protected $fillable = ['alias', 'source'];

    protected static function booted(): void
    {
        static::saving(function (self $alias): void {
            $alias->normalized_alias = app(NameNormalizer::class)->normalize($alias->alias);
        });
    }

    public function aliasable(): MorphTo
    {
        return $this->morphTo();
    }
}
