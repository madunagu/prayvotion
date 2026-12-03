<?php

declare(strict_types=1);

namespace App\Models\Concerns;

use App\Models\EntityAlias;
use Illuminate\Database\Eloquent\Relations\MorphMany;

trait HasAliases
{
    public function aliases(): MorphMany
    {
        return $this->morphMany(EntityAlias::class, 'aliasable');
    }

    public function addAlias(string $alias, string $source = 'user'): EntityAlias
    {
        /** @var EntityAlias $created */
        $created = $this->aliases()->create([
            'alias' => $alias,
            'source' => $source,
        ]);

        return $created;
    }
}
