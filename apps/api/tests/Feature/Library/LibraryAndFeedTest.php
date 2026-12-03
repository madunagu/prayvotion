<?php

declare(strict_types=1);

namespace Tests\Feature\Library;

use App\Enums\PublicationStatus;
use App\Models\Artist;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Media;
use App\Models\PlaybackHistory;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Auth;
use Tests\TestCase;

class LibraryAndFeedTest extends TestCase
{
    use RefreshDatabase;

    private function user(): User
    {
        return User::factory()->create();
    }

    public function test_like_and_follow_are_idempotent(): void
    {
        $user = $this->user();
        $media = Media::factory()->published()->create();
        $artist = Artist::factory()->create();

        $this->actingAs($user)->postJson('/api/v1/library/likes', ['media_id' => $media->getKey()])->assertOk();
        $this->actingAs($user)->postJson('/api/v1/library/likes', ['media_id' => $media->getKey()])->assertOk();
        $this->assertSame(1, Like::query()->count());

        $this->actingAs($user)->postJson('/api/v1/library/follows', ['type' => 'artists', 'entity_id' => $artist->getKey()])->assertOk();
        $this->actingAs($user)->postJson('/api/v1/library/follows', ['type' => 'artists', 'entity_id' => $artist->getKey()])->assertOk();
        $this->assertSame(1, Follow::query()->count());
        Auth::forgetGuards();
        $this->getJson('/api/v1/library/likes')->assertUnauthorized();
        $this->actingAs($user)->getJson('/api/v1/library/likes')->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_history_is_milestone_based_and_clearable(): void
    {
        $user = $this->user();
        $media = Media::factory()->published()->create();

        $this->actingAs($user)->postJson('/api/v1/library/history', [
            'media_id' => $media->getKey(),
            'position_ms' => 1000,
        ])->assertOk();
        $this->actingAs($user)->postJson('/api/v1/library/history', [
            'media_id' => $media->getKey(),
            'position_ms' => 5000,
        ])->assertOk();

        $this->assertSame(1, PlaybackHistory::query()->count(), 'Rapid updates coalesce');
        $this->assertSame(5000, PlaybackHistory::query()->first()->position_ms);

        $this->actingAs($user)->deleteJson('/api/v1/library/history')->assertOk();
        $this->assertSame(0, PlaybackHistory::query()->count());
    }

    public function test_feed_is_explainable_paginated_and_never_includes_unpublished_media(): void
    {
        $user = $this->user();
        $artist = Artist::factory()->create();
        $followed = Media::factory()->published()->create(['title' => 'Followed Media']);
        $followed->artists()->attach($artist);
        $private = Media::factory()->create([
            'title' => 'Secret Draft',
            'publication_status' => PublicationStatus::Draft,
        ]);
        Follow::query()->create([
            'user_id' => $user->getKey(),
            'followable_type' => 'artists',
            'followable_id' => $artist->getKey(),
        ]);

        $response = $this->actingAs($user)
            ->getJson('/api/v1/home?limit=10&page=1')
            ->assertOk()
            ->assertJsonStructure(['data' => [['media_id', 'title', 'score', 'reasons']]]);

        $titles = array_column($response->json('data'), 'title');
        $this->assertContains('Followed Media', $titles);
        $this->assertNotContains('Secret Draft', $titles);
        $this->assertContains('followed_entity', $response->json('data.0.reasons'));
    }

    public function test_home_requires_authentication(): void
    {
        $this->getJson('/api/v1/home')->assertUnauthorized();
    }
}
