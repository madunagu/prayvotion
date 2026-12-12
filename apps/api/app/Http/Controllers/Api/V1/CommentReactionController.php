<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Comments\Services\CommentReactionService;
use App\Domain\Comments\Services\CommentService;
use App\Enums\CommentReactionType;
use App\Http\Controllers\Controller;
use App\Models\Comment;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CommentReactionController extends Controller
{
    public function __construct(
        private readonly CommentReactionService $service,
        private readonly CommentService $comments,
    ) {}

    public function show(Request $request, Comment $comment): JsonResponse
    {
        abort_unless($comment->isVisible(), 404);
        $this->comments->assertPublicTarget($comment->commentable_type, $comment->commentable_id);

        return response()->json(['data' => $this->service->summary($comment, $request->user())]);
    }

    public function set(Request $request, Comment $comment): JsonResponse
    {
        $data = $request->validate([
            'reaction' => ['required', 'string', 'in:'.implode(',', CommentReactionType::values())],
        ]);

        return response()->json(['data' => $this->service->set(
            $request->user(),
            $comment,
            CommentReactionType::from($data['reaction']),
        )]);
    }

    public function remove(Request $request, Comment $comment): JsonResponse
    {
        return response()->json(['data' => $this->service->remove($request->user(), $comment)]);
    }
}
