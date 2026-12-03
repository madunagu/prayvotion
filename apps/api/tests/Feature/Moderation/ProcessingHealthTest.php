<?php

declare(strict_types=1);

namespace Tests\Feature\Moderation;

use App\Enums\ProcessingState;
use App\Enums\Role;
use App\Models\MediaProcessingStage;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ProcessingHealthTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_processing_health_and_retry_are_admin_only(): void
    {
        $admin = User::factory()->create();
        $admin->assignRole(Role::Admin->value);
        $user = User::factory()->create();
        $user->assignRole(Role::User->value);

        MediaProcessingStage::factory()->create(['state' => ProcessingState::RetryableFailed]);

        $this->actingAs($user)->getJson('/api/v1/admin/processing/health')->assertForbidden();

        $this->actingAs($admin)->getJson('/api/v1/admin/processing/health')->assertOk()
            ->assertJsonStructure(['data' => ['by_state', 'by_stage']]);
        $this->actingAs($admin)->getJson('/api/v1/admin/processing/failed')->assertOk()->assertJsonCount(1, 'data');

        $stage = MediaProcessingStage::query()->firstOrFail();
        $this->actingAs($admin)
            ->postJson("/api/v1/admin/processing/{$stage->getKey()}/retry")
            ->assertOk();
        $this->assertSame(ProcessingState::Queued, $stage->fresh()->state);
    }

    public function test_reactivate_user_is_admin_only_and_audited(): void
    {
        $admin = User::factory()->create();
        $admin->assignRole(Role::Admin->value);
        $inactive = User::factory()->create(['is_active' => false]);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/users/{$inactive->getKey()}/reactivate")
            ->assertOk();

        $this->assertTrue($inactive->fresh()->is_active);
        $this->assertDatabaseHas('admin_audit_logs', ['action' => 'user.reactivated']);
    }
}
