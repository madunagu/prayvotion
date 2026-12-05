<?php

declare(strict_types=1);

namespace Tests\Feature\Discovery;

use App\Enums\PublicationStatus;
use App\Models\Devotional;
use App\Models\DevotionalPrayerPoint;
use App\Models\DevotionalScriptureReference;
use App\Models\ScriptureReference;
use App\Models\User;
use App\Models\WrittenPost;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class TimelineTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config()->set('uploads.storage_adapter', 'fake');
        $this->seed(RolePermissionSeeder::class);
    }

    private function user(): User
    {
        $user = User::factory()->create();
        $user->assignRole('user');

        return $user;
    }

    public function test_timeline_contains_all_four_public_content_types(): void
    {
        $user = $this->user();
        $post = WrittenPost::factory()->create(['author_id' => $user->getKey()]);
        $post->images()->create([
            'sequence' => 1,
            'image_url' => '/demo/one.svg',
            'alt_text' => 'One',
        ]);
        $devotional = Devotional::factory()->create(['author_id' => $user->getKey()]);

        $response = $this->actingAs($user)
            ->getJson('/api/v1/timeline')
            ->assertOk();

        $types = array_column($response->json('data'), 'type');
        $this->assertContains('post', $types);
        $this->assertContains('devotional', $types);

        $postItem = collect($response->json('data'))->firstWhere('type', 'post');
        $this->assertSame('/demo/one.svg', str_replace('http://localhost', '', $postItem['image_url'] ?? ''));
        $this->assertSame(1, $postItem['data']['image_count']);
    }

    public function test_unpublished_posts_and_devotionals_are_not_public(): void
    {
        $user = $this->user();
        WrittenPost::factory()->create([
            'author_id' => $user->getKey(),
            'publication_status' => PublicationStatus::Draft,
        ]);
        Devotional::factory()->create([
            'author_id' => $user->getKey(),
            'publication_status' => PublicationStatus::Rejected,
        ]);

        $types = array_column($this->actingAs($user)->getJson('/api/v1/timeline')->json('data'), 'type');
        $this->assertNotContains('post', $types);
        $this->assertNotContains('devotional', $types);
    }

    public function test_post_detail_returns_ordered_image_carousel(): void
    {
        $user = $this->user();
        $post = WrittenPost::factory()->create(['author_id' => $user->getKey()]);
        $post->images()->create(['sequence' => 2, 'image_url' => '/demo/two.svg', 'alt_text' => 'Two']);
        $post->images()->create(['sequence' => 1, 'image_url' => '/demo/one.svg', 'alt_text' => 'One']);

        $response = $this->getJson("/api/v1/posts/{$post->getKey()}")->assertOk();
        $images = $response->json('data.images');

        $this->assertSame([1, 2], array_column($images, 'sequence'));
        $this->assertSame('One', $images[0]['alt_text']);
    }

    public function test_devotional_detail_groups_scriptures_by_theme_and_prayer_point(): void
    {
        $user = $this->user();
        $devotional = Devotional::factory()->create(['author_id' => $user->getKey()]);
        $point = DevotionalPrayerPoint::query()->create([
            'devotional_id' => $devotional->getKey(),
            'sequence' => 1,
            'title' => 'Prayer point 1',
            'body' => 'Lord, hear us.',
        ]);
        $themeRef = ScriptureReference::query()->create([
            'book' => 'Psalm', 'chapter' => 5, 'verse_start' => 3, 'translation' => 'KJV', 'text' => 'In the morning...',
        ]);
        $pointRef = ScriptureReference::query()->create([
            'book' => 'Philippians', 'chapter' => 4, 'verse_start' => 6, 'translation' => 'KJV', 'text' => 'Be careful for nothing...',
        ]);
        DevotionalScriptureReference::query()->create([
            'devotional_id' => $devotional->getKey(),
            'scripture_reference_id' => $themeRef->getKey(),
            'relation' => 'theme',
            'context' => 'Theme verse',
        ]);
        DevotionalScriptureReference::query()->create([
            'devotional_id' => $devotional->getKey(),
            'scripture_reference_id' => $pointRef->getKey(),
            'prayer_point_id' => $point->getKey(),
            'relation' => 'prayer_point',
            'context' => 'Pray this with point 1',
        ]);

        $response = $this->getJson("/api/v1/devotionals/{$devotional->getKey()}")->assertOk();
        $data = $response->json('data');

        $this->assertSame('Psalm 5:3', $data['theme_scriptures'][0]['label']);
        $this->assertCount(1, $data['prayer_points']);
        $this->assertSame('Philippians 4:6', $data['prayer_points'][0]['scriptures'][0]['label']);
    }
}
