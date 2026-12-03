<?php

declare(strict_types=1);

namespace Tests\Unit\Editorial;

use App\Domain\Editorial\Guards\SubmissionReviewGuard;
use App\Enums\Role;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use RuntimeException;
use Tests\TestCase;

class SubmissionReviewGuardTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_admin_can_review_another_users_submission(): void
    {
        $admin = User::factory()->create();
        $admin->assignRole(Role::Admin->value);
        $owner = User::factory()->create();

        $this->assertTrue(app(SubmissionReviewGuard::class)->canReview($admin, $owner->getKey()));
    }

    public function test_admin_cannot_approve_own_submission(): void
    {
        $admin = User::factory()->create();
        $admin->assignRole(Role::Admin->value);

        $guard = app(SubmissionReviewGuard::class);

        $this->assertFalse($guard->canReview($admin, $admin->getKey()));

        $this->expectException(RuntimeException::class);
        $this->expectExceptionMessage('own submission');
        $guard->ensureCanReview($admin, $admin->getKey());
    }

    public function test_plain_user_cannot_review(): void
    {
        $user = User::factory()->create();
        $user->assignRole(Role::User->value);
        $owner = User::factory()->create();

        $guard = app(SubmissionReviewGuard::class);

        $this->assertFalse($guard->canReview($user, $owner->getKey()));

        $this->expectException(RuntimeException::class);
        $guard->ensureCanReview($user, $owner->getKey());
    }
}
