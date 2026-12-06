<?php

declare(strict_types=1);

namespace App\Domain\Catalogue\Services;

use App\Domain\Identity\Services\AuditLogger;
use App\Enums\CategorizableType;
use App\Models\Categorizable;
use App\Models\Category;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use Illuminate\Database\Eloquent\Collection;

final class CategoryService
{
    public function __construct(private readonly AuditLogger $audit) {}

    /** @return Collection<int, Category> */
    public function for(CategorizableType $type, string $id): Collection
    {
        $linkIds = Categorizable::query()
            ->where('categorizable_type', $type)
            ->where('categorizable_id', $id)
            ->pluck('category_id');

        return Category::query()->whereIn('id', $linkIds)->orderBy('name')->get();
    }

    public function attach(User $actor, Category $category, CategorizableType $type, string $id): Categorizable
    {
        $this->assertEditor($actor);
        $this->assertTarget($type, $id);

        $link = Categorizable::query()->firstOrCreate([
            'category_id' => $category->getKey(),
            'categorizable_type' => $type,
            'categorizable_id' => $id,
        ]);

        if ($link->wasRecentlyCreated) {
            $this->audit->log($actor, 'category.attached', Category::class, $category->getKey(), after: [
                'type' => $type->value,
                'id' => $id,
            ]);
        }

        return $link;
    }

    public function detach(User $actor, Category $category, CategorizableType $type, string $id): void
    {
        $this->assertEditor($actor);
        $deleted = Categorizable::query()
            ->where('category_id', $category->getKey())
            ->where('categorizable_type', $type)
            ->where('categorizable_id', $id)
            ->delete();

        if ($deleted > 0) {
            $this->audit->log($actor, 'category.detached', Category::class, $category->getKey(), after: [
                'type' => $type->value,
                'id' => $id,
            ]);
        }
    }

    private function assertEditor(User $actor): void
    {
        if (! $actor->hasPermissionTo('manage.catalogue') && ! $actor->hasPermissionTo('review.submissions')) {
            abort(403);
        }
    }

    private function assertTarget(CategorizableType $type, string $id): void
    {
        $modelClass = $type === CategorizableType::Media ? Media::class : Event::class;
        if (! $modelClass::query()->whereKey($id)->exists()) {
            abort(404);
        }
    }
}
