<?php

declare(strict_types=1);

namespace App\Domain\Comments\Services;

use App\Domain\Identity\Services\AuditLogger;
use App\Enums\CommentableType;
use App\Models\Comment;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use RuntimeException;

final class CommentService
{
    public function __construct(private readonly AuditLogger $audit) {}

    /** @return class-string */
    public function resolveModelClass(CommentableType $type): string
    {
        return $type->modelClass();
    }

    public function assertPublicTarget(CommentableType $type, string $id): Model
    {
        $modelClass = $type->modelClass();
        $target = $modelClass::query()->findOrFail($id);

        $public = match ($type) {
            CommentableType::Media => $target->isPublic(),
            CommentableType::Post, CommentableType::Devotional => $target->isPublic(),
            CommentableType::Event => true,
        };

        if (! $public) {
            abort(404);
        }

        return $target;
    }

    public function create(User $user, CommentableType $type, string $id, string $body, ?string $parentId = null): Comment
    {
        $this->assertPublicTarget($type, $id);
        $body = trim($body);
        if ($body === '' || mb_strlen($body) > 2000) {
            throw new RuntimeException('Comment body must be 1–2000 characters.');
        }

        if ($parentId !== null) {
            $parent = Comment::query()->findOrFail($parentId);
            if (! $parent->isVisible()
                || $parent->commentable_type !== $type
                || $parent->commentable_id !== $id
                || $parent->parent_id !== null) {
                throw new RuntimeException('Invalid parent comment.');
            }
        }

        return Comment::query()->create([
            'user_id' => $user->getKey(),
            'commentable_type' => $type,
            'commentable_id' => $id,
            'parent_id' => $parentId,
            'body' => $body,
            'status' => 'visible',
        ]);
    }

    public function update(User $user, Comment $comment, string $body): Comment
    {
        $this->assertOwnerOrAdmin($user, $comment);
        $body = trim($body);
        if ($body === '' || mb_strlen($body) > 2000) {
            throw new RuntimeException('Comment body must be 1–2000 characters.');
        }
        $comment->update(['body' => $body]);

        return $comment->fresh();
    }

    public function delete(User $user, Comment $comment): void
    {
        $this->assertOwnerOrAdmin($user, $comment);
        $comment->update(['status' => 'deleted', 'body' => '']);
    }

    public function hide(User $admin, Comment $comment, string $reason): Comment
    {
        $this->assertAdmin($admin);
        $comment->update([
            'status' => 'hidden',
            'hidden_reason' => $reason,
            'moderated_by' => $admin->getKey(),
            'moderated_at' => now(),
        ]);
        $this->audit->log($admin, 'comment.hidden', Comment::class, $comment->getKey(), after: ['reason' => $reason]);

        return $comment->fresh();
    }

    public function restore(User $admin, Comment $comment): Comment
    {
        $this->assertAdmin($admin);
        $comment->update([
            'status' => 'visible',
            'hidden_reason' => null,
            'moderated_by' => $admin->getKey(),
            'moderated_at' => now(),
        ]);
        $this->audit->log($admin, 'comment.restored', Comment::class, $comment->getKey());

        return $comment->fresh();
    }

    private function assertOwnerOrAdmin(User $user, Comment $comment): void
    {
        if ($comment->user_id !== $user->getKey() && ! $user->hasPermissionTo('review.submissions')) {
            abort(403);
        }
    }

    private function assertAdmin(User $user): void
    {
        if (! $user->hasPermissionTo('review.submissions')) {
            abort(403);
        }
    }
}
