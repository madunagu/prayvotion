<?php

declare(strict_types=1);

namespace App\Domain\Comments\Services;

use App\Enums\CommentReactionType;
use App\Models\Comment;
use App\Models\CommentReaction;
use App\Models\User;

final class CommentReactionService
{
    public function __construct(private readonly CommentService $comments) {}

    /** @return array{counts: array<string, int>, my_reaction: ?string} */
    public function summary(Comment $comment, ?User $user): array
    {
        $rows = CommentReaction::query()
            ->where('comment_id', $comment->getKey())
            ->selectRaw('reaction, count(*) as total')
            ->groupBy('reaction')
            ->pluck('total', 'reaction');

        $counts = [];
        foreach (CommentReactionType::cases() as $type) {
            $counts[$type->value] = (int) ($rows[$type->value] ?? 0);
        }

        $mine = $user === null ? null : CommentReaction::query()
            ->where('comment_id', $comment->getKey())
            ->where('user_id', $user->getKey())
            ->value('reaction');

        return [
            'counts' => $counts,
            'my_reaction' => $mine?->value,
        ];
    }

    public function set(User $user, Comment $comment, CommentReactionType $reaction): array
    {
        $this->assertReactable($comment);

        $existing = CommentReaction::query()
            ->where('comment_id', $comment->getKey())
            ->where('user_id', $user->getKey())
            ->first();

        if ($existing !== null && $existing->reaction === $reaction) {
            $existing->delete();

            return $this->summary($comment, $user);
        }

        CommentReaction::query()->updateOrCreate([
            'comment_id' => $comment->getKey(),
            'user_id' => $user->getKey(),
        ], ['reaction' => $reaction]);

        return $this->summary($comment, $user);
    }

    public function remove(User $user, Comment $comment): array
    {
        $this->assertReactable($comment);
        CommentReaction::query()
            ->where('comment_id', $comment->getKey())
            ->where('user_id', $user->getKey())
            ->delete();

        return $this->summary($comment, $user);
    }

    private function assertReactable(Comment $comment): void
    {
        abort_unless($comment->isVisible(), 404);
        $this->comments->assertPublicTarget($comment->commentable_type, $comment->commentable_id);
    }
}
