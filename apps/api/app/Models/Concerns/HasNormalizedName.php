<?php

declare(strict_types=1);

namespace App\Models\Concerns;

use App\Domain\Catalogue\Services\NameNormalizer;
use Illuminate\Database\Eloquent\Model;

trait HasNormalizedName
{
    protected static function bootHasNormalizedName(): void
    {
        static::saving(function (Model $model): void {
            $source = $model->getAttribute('name') ?? $model->getAttribute('title') ?? '';
            $model->setAttribute('normalized_name', app(NameNormalizer::class)->normalize((string) $source));
        });
    }
}
