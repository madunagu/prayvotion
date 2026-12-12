<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\CommentReactionType;
use App\Models\CommentReaction;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<CommentReaction> */
class CommentReactionFactory extends Factory
{
    /** @return array<string, mixed> */
    public function definition(): array
    {
        return [
            'comment_id' => Str::ulid()->toBase32(),
            'user_id' => User::factory(),
            'reaction' => CommentReactionType::Like,
        ];
    }
}
