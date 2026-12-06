<?php

declare(strict_types=1);

namespace Tests\Feature\Catalogue;

use App\Models\Category;
use App\Models\Event;
use App\Models\Media;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CategoryTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_one_media_can_have_many_categories_and_one_category_many_media(): void
    {
        $worship = Category::query()->create(['name' => 'Worship', 'slug' => 'worship']);
        $prophetic = Category::query()->create(['name' => 'Prophetic', 'slug' => 'prophetic']);
        $a = Media::factory()->published()->create();
        $b = Media::factory()->published()->create();
        $user = User::factory()->create();
        $user->assignRole('admin');

        foreach ([[$worship, $a], [$prophetic, $a], [$worship, $b]] as [$category, $media]) {
            $this->actingAs($user)->postJson("/api/v1/categories/{$category->getKey()}/attach", [
                'type' => 'media', 'id' => $media->getKey(),
            ])->assertOk();
        }

        $this->getJson('/api/v1/categories?type=media&id='.$a->getKey())
            ->assertOk()->assertJsonCount(2, 'data');
        $this->getJson('/api/v1/categories?type=media&id='.$b->getKey())
            ->assertOk()->assertJsonCount(1, 'data');

        // Idempotent attach.
        $this->actingAs($user)->postJson("/api/v1/categories/{$worship->getKey()}/attach", [
            'type' => 'media', 'id' => $a->getKey(),
        ])->assertOk();
        $this->getJson('/api/v1/categories?type=media&id='.$a->getKey())
            ->assertOk()->assertJsonCount(2, 'data');
    }

    public function test_events_can_be_categorized_and_plain_users_cannot_attach(): void
    {
        $category = Category::query()->create(['name' => 'Worship Night', 'slug' => 'worship-night']);
        $event = Event::factory()->create();
        $user = User::factory()->create();
        $user->assignRole('user');

        $this->actingAs($user)->postJson("/api/v1/categories/{$category->getKey()}/attach", [
            'type' => 'event', 'id' => $event->getKey(),
        ])->assertForbidden();

        $admin = User::factory()->create();
        $admin->assignRole('admin');
        $this->actingAs($admin)->postJson("/api/v1/categories/{$category->getKey()}/attach", [
            'type' => 'event', 'id' => $event->getKey(),
        ])->assertOk();
        $this->getJson('/api/v1/categories?type=event&id='.$event->getKey())
            ->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_arbitrary_target_type_is_rejected(): void
    {
        $category = Category::query()->create(['name' => 'X', 'slug' => 'x']);
        $admin = User::factory()->create();
        $admin->assignRole('admin');

        $this->actingAs($admin)->postJson("/api/v1/categories/{$category->getKey()}/attach", [
            'type' => 'user', 'id' => $admin->getKey(),
        ])->assertStatus(422);
    }
}
