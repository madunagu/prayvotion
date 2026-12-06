<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\CommentableType;
use App\Models\Comment;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<Comment> */
class CommentFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'commentable_type' => CommentableType::Post,
            'commentable_id' => Str::ulid()->toBase32(),
            'body' => fake()->sentence(),
            'status' => 'visible',
        ];
    }
}
