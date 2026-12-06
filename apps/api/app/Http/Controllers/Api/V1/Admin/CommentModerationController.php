<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Domain\Comments\Services\CommentService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CommentResource;
use App\Models\Comment;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class CommentModerationController extends Controller
{
    public function __construct(private readonly CommentService $service) {}

    public function index(): AnonymousResourceCollection
    {
        return CommentResource::collection(
            Comment::query()->whereIn('status', ['hidden', 'flagged'])->with('author')->latest()->paginate(20),
        );
    }

    public function hide(Request $request, Comment $comment): CommentResource
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:500']]);

        return new CommentResource(
            $this->service->hide($request->user(), $comment, $data['reason'])->load('author'),
        );
    }

    public function restore(Request $request, Comment $comment): CommentResource
    {
        return new CommentResource(
            $this->service->restore($request->user(), $comment)->load('author'),
        );
    }
}
