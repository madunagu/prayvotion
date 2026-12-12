<?php

declare(strict_types=1);

namespace Tests\Feature\Catalogue;

use App\Enums\CategorizableType;
use App\Enums\CommentableType;
use App\Models\Categorizable;
use App\Models\Category;
use App\Models\Comment;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ReactionsAndFiltersTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_reaction_toggle_and_replace(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $post = Media::factory()->published()->create();
        $comment = Comment::factory()->create([
            'commentable_type' => CommentableType::Media,
            'commentable_id' => $post->getKey(),
        ]);

        $this->actingAs($user)->postJson("/api/v1/comments/{$comment->getKey()}/reactions", ['reaction' => 'pray'])
            ->assertOk()->assertJsonPath('data.my_reaction', 'pray')
            ->assertJsonPath('data.counts.pray', 1);

        $this->actingAs($user)->postJson("/api/v1/comments/{$comment->getKey()}/reactions", ['reaction' => 'pray'])
            ->assertOk()->assertJsonPath('data.my_reaction', null)
            ->assertJsonPath('data.counts.pray', 0);

        $this->actingAs($user)->postJson("/api/v1/comments/{$comment->getKey()}/reactions", ['reaction' => 'amen'])
            ->assertOk()->assertJsonPath('data.my_reaction', 'amen');

        $this->actingAs($user)->deleteJson("/api/v1/comments/{$comment->getKey()}/reactions")
            ->assertOk()->assertJsonPath('data.my_reaction', null);
    }

    public function test_invalid_reaction_and_hidden_comment_are_rejected(): void
    {
        $user = User::factory()->create();
        $comment = Comment::factory()->create(['status' => 'hidden']);

        $this->actingAs($user)->postJson("/api/v1/comments/{$comment->getKey()}/reactions", ['reaction' => 'hate'])
            ->assertStatus(422);
        $this->getJson("/api/v1/comments/{$comment->getKey()}/reactions")->assertNotFound();
    }

    public function test_category_filter_and_event_detail(): void
    {
        $category = Category::query()->create(['name' => 'Worship', 'slug' => 'worship']);
        $media = Media::factory()->published()->create();
        $event = Event::factory()->create();
        foreach ([[CategorizableType::Media, $media], [CategorizableType::Event, $event]] as [$type, $target]) {
            Categorizable::query()->create([
                'category_id' => $category->getKey(),
                'categorizable_type' => $type,
                'categorizable_id' => $target->getKey(),
            ]);
        }

        $viewer = User::factory()->create();
        $viewer->assignRole('user');
        $this->actingAs($viewer)->getJson('/api/v1/timeline?category=worship')->assertOk()
            ->assertJsonFragment(['id' => $media->getKey()]);
        $this->getJson('/api/v1/media?category=worship')->assertOk()
            ->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/events?category=worship')->assertOk()
            ->assertJsonCount(1, 'data');

        $this->getJson("/api/v1/events/{$event->getKey()}")->assertOk()
            ->assertJsonPath('data.id', $event->getKey())
            ->assertJsonPath('data.categories.0.slug', 'worship');
    }
}
