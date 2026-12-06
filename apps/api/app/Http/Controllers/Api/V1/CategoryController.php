<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Catalogue\Services\CategoryService;
use App\Enums\CategorizableType;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CategoryResource;
use App\Models\Category;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class CategoryController extends Controller
{
    public function __construct(private readonly CategoryService $service) {}

    public function index(Request $request): AnonymousResourceCollection|JsonResponse
    {
        $data = $request->validate([
            'type' => ['sometimes', 'string', 'in:'.implode(',', CategorizableType::values())],
            'id' => ['required_with:type', 'ulid'],
        ]);

        if (isset($data['type'])) {
            $categories = $this->service->for(
                CategorizableType::from($data['type']),
                $data['id'],
            );

            return CategoryResource::collection($categories);
        }

        return CategoryResource::collection(Category::query()->orderBy('name')->get());
    }

    public function attach(Request $request, Category $category): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', 'string', 'in:'.implode(',', CategorizableType::values())],
            'id' => ['required', 'ulid'],
        ]);
        $this->service->attach(
            $request->user(),
            $category,
            CategorizableType::from($data['type']),
            $data['id'],
        );

        return response()->json(['message' => 'Category attached.']);
    }

    public function detach(Request $request, Category $category): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', 'string', 'in:'.implode(',', CategorizableType::values())],
            'id' => ['required', 'ulid'],
        ]);
        $this->service->detach(
            $request->user(),
            $category,
            CategorizableType::from($data['type']),
            $data['id'],
        );

        return response()->json(['message' => 'Category detached.']);
    }
}
