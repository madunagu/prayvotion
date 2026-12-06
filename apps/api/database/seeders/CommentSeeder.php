<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\CommentableType;
use App\Models\Comment;
use App\Models\Devotional;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use App\Models\WrittenPost;
use Illuminate\Database\Seeder;

class CommentSeeder extends Seeder
{
    public function run(): void
    {
        $users = User::query()->whereIn('email', ['dev@example.com', 'editor@example.com'])->get();
        if ($users->count() < 2) {
            return;
        }

        $targets = [
            [CommentableType::Media, Media::query()->where('title', 'My Desire')->first()],
            [CommentableType::Post, WrittenPost::query()->first()],
            [CommentableType::Devotional, Devotional::query()->first()],
            [CommentableType::Event, Event::query()->first()],
        ];

        $index = 0;
        foreach ($targets as [$type, $target]) {
            if ($target === null) {
                continue;
            }
            $comment = Comment::query()->firstOrCreate([
                'user_id' => $users[$index % 2]->getKey(),
                'commentable_type' => $type,
                'commentable_id' => $target->getKey(),
                'body' => 'This blessed me today. Thank you for sharing.',
            ], ['status' => 'visible']);
            Comment::query()->firstOrCreate([
                'user_id' => $users[($index + 1) % 2]->getKey(),
                'commentable_type' => $type,
                'commentable_id' => $target->getKey(),
                'parent_id' => $comment->getKey(),
                'body' => 'Amen — truly uplifting.',
            ], ['status' => 'visible']);
            $index++;
        }
    }
}
