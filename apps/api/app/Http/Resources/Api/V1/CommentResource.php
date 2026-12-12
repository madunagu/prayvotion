<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Domain\Comments\Services\CommentReactionService;
use App\Models\Comment;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Comment */
class CommentResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->getKey(),
            'parent_id' => $this->parent_id,
            'body' => $this->body,
            'created_at' => $this->created_at?->toISOString(),
            'updated_at' => $this->updated_at?->toISOString(),
            'author' => $this->whenLoaded('author', function (): array {
                /** @var User|null $author */
                $author = $this->author;

                return [
                    'id' => $author?->getKey(),
                    'name' => $author?->name,
                ];
            }),
            'reactions' => app(CommentReactionService::class)->summary(
                $this->resource,
                request()->user(),
            ),
            'reply_count' => $this->whenCounted('replies'),
            'replies' => $this->whenLoaded('replies', fn () => CommentResource::collection($this->replies)),
        ];
    }
}
