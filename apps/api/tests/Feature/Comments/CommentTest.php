<?php

declare(strict_types=1);

namespace Tests\Feature\Comments;

use App\Enums\CommentableType;
use App\Enums\PublicationStatus;
use App\Models\Comment;
use App\Models\Devotional;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use App\Models\WrittenPost;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CommentTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    private function user(string $role = 'user'): User
    {
        $user = User::factory()->create();
        $user->assignRole($role);

        return $user;
    }

    public function test_comments_work_on_all_public_content_types(): void
    {
        $user = $this->user();
        $targets = [
            [CommentableType::Media, Media::factory()->published()->create()->getKey()],
            [CommentableType::Post, WrittenPost::factory()->create()->getKey()],
            [CommentableType::Devotional, Devotional::factory()->create()->getKey()],
            [CommentableType::Event, Event::factory()->create()->getKey()],
        ];

        foreach ($targets as [$type, $id]) {
            $created = $this->actingAs($user)->postJson('/api/v1/comments', [
                'type' => $type->value,
                'id' => $id,
                'body' => 'A blessed comment',
            ])->assertCreated();

            $this->assertSame('A blessed comment', $created->json('data.body'));

            $this->getJson('/api/v1/comments?type='.$type->value.'&id='.$id)
                ->assertOk()
                ->assertJsonCount(1, 'data');
        }
    }

    public function test_pending_media_comments_are_not_public(): void
    {
        $user = $this->user();
        $media = Media::factory()->create(['publication_status' => PublicationStatus::Draft]);

        $this->getJson('/api/v1/comments?type=media&id='.$media->getKey())->assertNotFound();
        $this->actingAs($user)->postJson('/api/v1/comments', [
            'type' => 'media', 'id' => $media->getKey(), 'body' => 'hidden',
        ])->assertNotFound();
    }

    public function test_only_author_or_admin_can_edit_and_delete(): void
    {
        $author = $this->user();
        $other = $this->user();
        $post = WrittenPost::factory()->create();
        $comment = Comment::factory()->create([
            'user_id' => $author->getKey(),
            'commentable_type' => CommentableType::Post,
            'commentable_id' => $post->getKey(),
        ]);

        $this->actingAs($other)->patchJson("/api/v1/comments/{$comment->getKey()}", ['body' => 'hacked'])->assertForbidden();
        $this->actingAs($author)->patchJson("/api/v1/comments/{$comment->getKey()}", ['body' => 'edited'])->assertOk();
        $this->assertSame('edited', $comment->fresh()->body);
        $this->actingAs($other)->deleteJson("/api/v1/comments/{$comment->getKey()}")->assertForbidden();
        $this->actingAs($author)->deleteJson("/api/v1/comments/{$comment->getKey()}")->assertOk();
        $this->assertSame('deleted', $comment->fresh()->status);
    }

    public function test_threaded_replies_and_admin_moderation(): void
    {
        $user = $this->user();
        $admin = $this->user('admin');
        $post = WrittenPost::factory()->create();
        $parent = Comment::factory()->create([
            'user_id' => $user->getKey(),
            'commentable_type' => CommentableType::Post,
            'commentable_id' => $post->getKey(),
        ]);
        $reply = $this->actingAs($user)->postJson('/api/v1/comments', [
            'type' => 'post', 'id' => $post->getKey(), 'body' => 'reply', 'parent_id' => $parent->getKey(),
        ])->assertCreated()->json('data.id');

        $this->getJson("/api/v1/comments/{$parent->getKey()}/replies")->assertOk()->assertJsonCount(1, 'data');

        $this->actingAs($admin)->postJson("/api/v1/admin/comments/{$reply}/hide", ['reason' => 'Spam'])->assertOk();
        $this->getJson("/api/v1/comments/{$parent->getKey()}/replies")->assertOk()->assertJsonCount(0, 'data');
        $this->assertDatabaseHas('admin_audit_logs', ['action' => 'comment.hidden']);

        $this->actingAs($admin)->postJson("/api/v1/admin/comments/{$reply}/restore")->assertOk();
        $this->getJson("/api/v1/comments/{$parent->getKey()}/replies")->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_comment_creation_requires_auth_and_valid_body(): void
    {
        $post = WrittenPost::factory()->create();
        $this->postJson('/api/v1/comments', ['type' => 'post', 'id' => $post->getKey(), 'body' => 'x'])->assertUnauthorized();

        $this->actingAs($this->user())->postJson('/api/v1/comments', [
            'type' => 'post', 'id' => $post->getKey(), 'body' => str_repeat('a', 2001),
        ])->assertStatus(422);
    }
}
