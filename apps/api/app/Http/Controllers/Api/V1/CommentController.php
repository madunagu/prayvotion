<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Domain\Comments\Services\CommentService;
use App\Enums\CommentableType;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CommentResource;
use App\Models\Comment;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use RuntimeException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

class CommentController extends Controller
{
    public function __construct(private readonly CommentService $service) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $data = $request->validate([
            'type' => ['required', 'string', 'in:'.implode(',', CommentableType::values())],
            'id' => ['required', 'ulid'],
            'page' => ['sometimes', 'integer', 'min:1'],
        ]);
        $type = CommentableType::from($data['type']);
        $this->service->assertPublicTarget($type, $data['id']);

        $comments = Comment::query()
            ->where('commentable_type', $type)
            ->where('commentable_id', $data['id'])
            ->whereNull('parent_id')
            ->where('status', 'visible')
            ->with('author')
            ->withCount('replies')
            ->latest()
            ->paginate(20);

        return CommentResource::collection($comments);
    }

    public function replies(Comment $comment): AnonymousResourceCollection
    {
        abort_unless($comment->isVisible() && $comment->parent_id === null, 404);
        $this->service->assertPublicTarget($comment->commentable_type, $comment->commentable_id);

        return CommentResource::collection(
            $comment->replies()->with('author')->latest()->paginate(20),
        );
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', 'string', 'in:'.implode(',', CommentableType::values())],
            'id' => ['required', 'ulid'],
            'body' => ['required', 'string', 'max:2000'],
            'parent_id' => ['sometimes', 'nullable', 'ulid'],
        ]);

        try {
            $comment = $this->service->create(
                $request->user(),
                CommentableType::from($data['type']),
                $data['id'],
                $data['body'],
                $data['parent_id'] ?? null,
            );
        } catch (HttpExceptionInterface $exception) {
            throw $exception; // preserve 404 from visibility checks
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }

        return (new CommentResource($comment->load('author')))->response()->setStatusCode(201);
    }

    public function update(Request $request, Comment $comment): CommentResource
    {
        $data = $request->validate(['body' => ['required', 'string', 'max:2000']]);
        abort_unless($comment->isVisible(), 404);

        try {
            return new CommentResource($this->service->update($request->user(), $comment, $data['body'])->load('author'));
        } catch (HttpExceptionInterface $exception) {
            throw $exception; // preserve 403 from authorization checks
        } catch (RuntimeException $exception) {
            abort(422, $exception->getMessage());
        }
    }

    public function destroy(Request $request, Comment $comment): JsonResponse
    {
        abort_unless($comment->isVisible(), 404);
        $this->service->delete($request->user(), $comment);

        return response()->json(['message' => 'Comment deleted.']);
    }
}
