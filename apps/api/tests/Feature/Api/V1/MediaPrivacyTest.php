<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Enums\Role;
use App\Models\Media;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MediaPrivacyTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    private function actingAsRole(string $role): User
    {
        $user = User::factory()->create();
        $user->assignRole($role);

        return $user;
    }

    public function test_published_media_is_public(): void
    {
        $media = Media::factory()->published()->create();

        $this->getJson("/api/v1/media/{$media->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.is_public', true);
    }

    public function test_pending_media_is_hidden_from_other_users(): void
    {
        $owner = $this->actingAsRole(Role::User->value);
        $other = $this->actingAsRole(Role::User->value);
        $media = Media::factory()->create(['owner_id' => $owner->getKey()]);

        $this->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();

        $this->actingAs($other)
            ->getJson("/api/v1/media/{$media->getKey()}")
            ->assertForbidden();
    }

    public function test_owner_can_view_own_pending_media(): void
    {
        $owner = $this->actingAsRole(Role::User->value);
        $media = Media::factory()->create(['owner_id' => $owner->getKey()]);

        $this->actingAs($owner)
            ->getJson("/api/v1/media/{$media->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.is_public', false);
    }

    public function test_admin_can_view_pending_media_for_review(): void
    {
        $admin = $this->actingAsRole(Role::Admin->value);
        $media = Media::factory()->create();

        $this->actingAs($admin)
            ->getJson("/api/v1/media/{$media->getKey()}")
            ->assertOk();
    }
}
