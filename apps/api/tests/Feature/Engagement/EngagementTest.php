<?php

declare(strict_types=1);

namespace Tests\Feature\Engagement;

use App\Enums\PublicationStatus;
use App\Models\Devotional;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use App\Models\WrittenPost;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Auth;
use Tests\TestCase;

class EngagementTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_media_like_toggles_and_view_counts_increment(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $media = Media::factory()->published()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/media/{$media->getKey()}/like")
            ->assertOk()
            ->assertJsonPath('data.liked_by_me', true)
            ->assertJsonPath('data.like_count', 1)
            ->assertJsonPath('data.view_count', 0);

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/media/{$media->getKey()}/like")
            ->assertOk()
            ->assertJsonPath('data.liked_by_me', false)
            ->assertJsonPath('data.like_count', 0);

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/media/{$media->getKey()}/view")
            ->assertOk()
            ->assertJsonPath('data.view_count', 1);

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/media/{$media->getKey()}/view")
            ->assertOk()
            ->assertJsonPath('data.view_count', 2);
    }

    public function test_media_resource_exposes_counts_and_library_like_stays_in_sync(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $media = Media::factory()->published()->create();

        $this->actingAs($user)
            ->postJson('/api/v1/library/likes', ['media_id' => $media->getKey()])
            ->assertOk();

        $this->actingAs($user)
            ->getJson("/api/v1/media/{$media->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.like_count', 1)
            ->assertJsonPath('data.liked_by_me', true)
            ->assertJsonPath('data.view_count', 0);
    }

    public function test_post_and_devotional_likes_views_and_counts(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $post = WrittenPost::factory()->create();
        $devotional = Devotional::factory()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/post/{$post->getKey()}/like")
            ->assertOk()
            ->assertJsonPath('data.like_count', 1);

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/devotional/{$devotional->getKey()}/view")
            ->assertOk()
            ->assertJsonPath('data.view_count', 1);

        $this->actingAs($user)
            ->getJson("/api/v1/posts/{$post->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.like_count', 1)
            ->assertJsonPath('data.liked_by_me', true);

        $this->actingAs($user)
            ->getJson("/api/v1/devotionals/{$devotional->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.view_count', 1);
    }

    public function test_event_like_counts_appear_on_detail(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $event = Event::factory()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/event/{$event->getKey()}/like")
            ->assertOk()
            ->assertJsonPath('data.like_count', 1);

        $this->actingAs($user)
            ->getJson("/api/v1/events/{$event->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.like_count', 1)
            ->assertJsonPath('data.liked_by_me', true);
    }

    public function test_public_detail_resolves_user_from_bearer_token(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $post = WrittenPost::factory()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/post/{$post->getKey()}/like")
            ->assertOk()
            ->assertJsonPath('data.liked_by_me', true);

        // No actingAs: the public route must resolve the user from the
        // bearer token alone (optional-auth middleware).
        $token = $user->createToken('mobile')->plainTextToken;
        $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson("/api/v1/posts/{$post->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.liked_by_me', true)
            ->assertJsonPath('data.like_count', 1);
    }

    public function test_public_detail_anonymous_sees_counts_but_not_liked(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $post = WrittenPost::factory()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/post/{$post->getKey()}/like")
            ->assertOk();

        // actingAs caches the guard user in-process; reset to simulate a
        // fresh anonymous request (same pattern as AuthTest).
        Auth::forgetGuards();

        $this->getJson("/api/v1/posts/{$post->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.liked_by_me', false)
            ->assertJsonPath('data.like_count', 1);
    }

    public function test_unpublished_and_past_targets_are_not_likeable_or_viewable(): void
    {
        $user = User::factory()->create();
        $user->assignRole('user');
        $draftPost = WrittenPost::factory()->create([
            'publication_status' => PublicationStatus::Draft,
            'published_at' => null,
        ]);
        $draftMedia = Media::factory()->create(); // factory default is draft
        $pastEvent = Event::factory()->create([
            'starts_at' => now()->subDay(),
        ]);

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/post/{$draftPost->getKey()}/like")
            ->assertNotFound();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/media/{$draftMedia->getKey()}/view")
            ->assertNotFound();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/event/{$pastEvent->getKey()}/like")
            ->assertNotFound();

        $this->actingAs($user)
            ->postJson("/api/v1/engagement/bogus/{$pastEvent->getKey()}/like")
            ->assertNotFound();
    }
}
