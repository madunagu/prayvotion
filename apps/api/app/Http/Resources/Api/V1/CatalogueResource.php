<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Domain\Catalogue\CatalogueTypes;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Carbon;

/** @mixin Model */
class CatalogueResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        /** @var Model $model */
        $model = $this->resource;
        $class = get_class($model);
        $type = array_search($class, CatalogueTypes::MAP, true);
        $createdAt = $model->getAttribute('created_at');

        return [
            'id' => $model->getKey(),
            'type' => $type === false ? null : $type,
            'name' => $model->getAttribute('name') ?? $model->getAttribute('title'),
            'normalized_name' => $model->getAttribute('normalized_name'),
            'aliases' => $this->whenLoaded('aliases', fn () => $model->getRelation('aliases')->pluck('alias')->values()->all()),
            'created_at' => $createdAt instanceof Carbon ? $createdAt->toISOString() : null,
        ];
    }
}
