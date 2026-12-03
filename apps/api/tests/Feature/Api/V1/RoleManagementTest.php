<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Enums\Role;
use App\Models\AdminAuditLog;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RoleManagementTest extends TestCase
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

    public function test_plain_user_cannot_list_users(): void
    {
        $user = $this->actingAsRole(Role::User->value);

        $this->actingAs($user)->getJson('/api/v1/admin/users')->assertForbidden();
    }

    public function test_admin_can_view_users_but_cannot_assign_roles(): void
    {
        $admin = $this->actingAsRole(Role::Admin->value);
        $target = $this->actingAsRole(Role::User->value);

        $this->actingAs($admin)->getJson('/api/v1/admin/users')->assertOk();

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'admin'])
            ->assertForbidden();

        $this->assertFalse($target->fresh()->hasRole(Role::Admin->value));
    }

    public function test_super_admin_can_assign_admin_role_and_it_is_audited(): void
    {
        $super = $this->actingAsRole(Role::SuperAdmin->value);
        $target = $this->actingAsRole(Role::User->value);

        $response = $this->actingAs($super)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'admin'])
            ->assertOk();
        $this->assertContains('admin', $response->json('data.roles'));

        $this->assertTrue($target->fresh()->hasRole(Role::Admin->value));
        $this->assertDatabaseHas('admin_audit_logs', [
            'actor_id' => $super->getKey(),
            'target_id' => $target->getKey(),
            'action' => 'role.assigned',
        ]);
    }

    public function test_super_admin_can_revoke_admin_role(): void
    {
        $super = $this->actingAsRole(Role::SuperAdmin->value);
        $admin = $this->actingAsRole(Role::Admin->value);

        $this->actingAs($super)
            ->deleteJson("/api/v1/admin/users/{$admin->getKey()}/roles/admin")
            ->assertOk();

        $this->assertFalse($admin->fresh()->hasRole(Role::Admin->value));
        $this->assertDatabaseHas('admin_audit_logs', ['action' => 'role.revoked']);
    }

    public function test_plain_user_role_cannot_be_assigned_through_admin_endpoint(): void
    {
        $super = $this->actingAsRole(Role::SuperAdmin->value);
        $target = $this->actingAsRole(Role::User->value);

        $this->actingAs($super)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'user'])
            ->assertUnprocessable();
    }

    public function test_final_super_admin_cannot_be_demoted(): void
    {
        $super = $this->actingAsRole(Role::SuperAdmin->value);

        $this->actingAs($super)
            ->deleteJson("/api/v1/admin/users/{$super->getKey()}/roles/super_admin")
            ->assertForbidden();

        $this->assertTrue($super->fresh()->hasRole(Role::SuperAdmin->value));
    }

    public function test_final_super_admin_can_be_demoted_when_another_exists(): void
    {
        $first = $this->actingAsRole(Role::SuperAdmin->value);
        $second = $this->actingAsRole(Role::SuperAdmin->value);

        $this->actingAs($first)
            ->deleteJson("/api/v1/admin/users/{$second->getKey()}/roles/super_admin")
            ->assertOk();

        $this->assertFalse($second->fresh()->hasRole(Role::SuperAdmin->value));
    }

    public function test_final_super_admin_cannot_be_deactivated(): void
    {
        $super = $this->actingAsRole(Role::SuperAdmin->value);

        $this->actingAs($super)
            ->postJson("/api/v1/admin/users/{$super->getKey()}/deactivate")
            ->assertForbidden();

        $this->assertTrue((bool) $super->fresh()->is_active);
    }

    public function test_audit_logs_require_system_permission(): void
    {
        $admin = $this->actingAsRole(Role::Admin->value);
        $super = $this->actingAsRole(Role::SuperAdmin->value);
        $target = $this->actingAsRole(Role::User->value);

        $this->actingAs($super)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'admin'])
            ->assertOk();

        $this->actingAs($admin)->getJson('/api/v1/admin/audit-logs')->assertForbidden();
        $this->actingAs($super)->getJson('/api/v1/admin/audit-logs')->assertOk();
        $this->assertGreaterThan(0, AdminAuditLog::query()->count());
    }

    public function test_audit_logs_do_not_leak_tokens_or_secrets(): void
    {
        $super = $this->actingAsRole(Role::SuperAdmin->value);
        $target = $this->actingAsRole(Role::User->value);

        $this->actingAs($super)
            ->withHeader('X-Request-Id', 'correlation-123')
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'admin'])
            ->assertOk();

        $log = AdminAuditLog::query()->latest('created_at')->firstOrFail();
        $this->assertSame('correlation-123', $log->request_id);
        $this->assertStringNotContainsString('password', json_encode($log->toArray()));
    }
}
