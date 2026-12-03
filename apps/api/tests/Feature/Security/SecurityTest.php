<?php

declare(strict_types=1);

namespace Tests\Feature\Security;

use App\Enums\EditorialState;
use App\Enums\PublicationStatus;
use App\Enums\Role;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\Playlist;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class SecurityTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    private function user(string $role = Role::User->value): User
    {
        $user = User::factory()->create(['password' => Hash::make('password123')]);
        $user->assignRole($role);

        return $user;
    }

    // --- IDOR ---
    public function test_idor_cannot_access_another_users_submission(): void
    {
        $owner = $this->user();
        $other = $this->user();
        $media = Media::factory()->create(['owner_id' => $owner->getKey()]);
        $submission = MediaSubmission::factory()->create(['media_id' => $media->getKey(), 'owner_id' => $owner->getKey()]);

        $this->actingAs($other)->getJson("/api/v1/submissions/{$submission->getKey()}")->assertForbidden();
    }

    public function test_idor_cannot_access_another_users_playlist(): void
    {
        $owner = $this->user();
        $other = $this->user();
        $playlist = Playlist::factory()->create(['user_id' => $owner->getKey(), 'visibility' => 'private']);

        $this->actingAs($other)->getJson("/api/v1/playlists/{$playlist->getKey()}")->assertForbidden();
        $this->actingAs($other)->deleteJson("/api/v1/playlists/{$playlist->getKey()}")->assertForbidden();
    }

    // --- mass assignment ---
    public function test_mass_assignment_of_role_and_approval_is_ignored(): void
    {
        $user = $this->user();

        $this->actingAs($user)->postJson('/api/v1/auth/register', [
            'name' => 'Mallory',
            'email' => 'mallory@example.com',
            'password' => 'password123',
            'password_confirmation' => 'password123',
            'role' => 'super_admin',
            'is_active' => true,
        ])->assertCreated();

        $mallory = User::query()->where('email', 'mallory@example.com')->firstOrFail();
        $this->assertFalse($mallory->hasRole('super_admin'));
        $this->assertTrue($mallory->hasRole('user'));
    }

    public function test_submission_mass_assignment_cannot_set_approval(): void
    {
        $user = $this->user();
        $media = Media::factory()->create(['owner_id' => $user->getKey()]);

        $submission = MediaSubmission::factory()->create([
            'media_id' => $media->getKey(),
            'owner_id' => $user->getKey(),
            'editorial_status' => EditorialState::Draft,
        ]);

        $this->actingAs($user)->patchJson("/api/v1/submissions/{$submission->getKey()}", [
            'editorial_status' => 'approved',
            'publication_status' => 'published',
            'reviewed_by' => 'x',
        ])->assertOk();

        $this->assertNotSame('approved', $submission->fresh()->editorial_status->value);
        $this->assertSame(PublicationStatus::Draft, $media->fresh()->publication_status);
    }

    // --- role escalation ---
    public function test_plain_user_cannot_grant_roles(): void
    {
        $user = $this->user();
        $target = $this->user();

        $this->actingAs($user)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'admin'])
            ->assertForbidden();
    }

    public function test_admin_cannot_grant_super_admin(): void
    {
        $admin = $this->user(Role::Admin->value);
        $target = $this->user();

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'super_admin'])
            ->assertForbidden();
    }

    // --- search filter injection ---
    public function test_search_rejects_arbitrary_filter_injection(): void
    {
        $this->user();
        Auth::forgetGuards();
        $this->getJson('/api/v1/search?q=valid&segment_type='.urlencode('x" OR 1=1'))->assertStatus(422);
        $this->getJson('/api/v1/search?q='.str_repeat('a', 500))->assertStatus(422);
    }

    // --- pending media never public ---
    public function test_pending_media_not_in_public_media_or_playback(): void
    {
        $media = Media::factory()->create(['publication_status' => PublicationStatus::PendingReview]);

        $this->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();
        $this->getJson("/api/v1/media/{$media->getKey()}/playback")->assertStatus(409);
    }

    // --- admin self-approval ---
    public function test_admin_self_approval_blocked(): void
    {
        $admin = $this->user(Role::Admin->value);
        $media = Media::factory()->create(['owner_id' => $admin->getKey()]);
        $submission = MediaSubmission::factory()->create([
            'media_id' => $media->getKey(),
            'owner_id' => $admin->getKey(),
            'editorial_status' => EditorialState::PendingApproval,
            'rights_confirmed' => true,
            'metadata_snapshot' => ['user_confirmed' => ['title' => 'x']],
        ]);

        $this->actingAs($admin)->postJson("/api/v1/admin/reviews/{$submission->getKey()}/approve")->assertStatus(422);
    }

    // --- upload path manipulation / spoofing ---
    public function test_upload_object_key_is_server_generated_and_not_spoofable(): void
    {
        config()->set('uploads.storage_adapter', 'fake');
        $user = $this->user();

        $response = $this->actingAs($user)->postJson('/api/v1/uploads', [
            'idempotency_key' => 'k1',
            'type' => 'audio',
            'original_filename' => '../../etc/passwd.mp3',
            'mime' => 'audio/mpeg',
            'size' => 1000,
            'object_key' => 'public/evil.mp3',
        ])->assertCreated();

        $key = $response->json('data.object_key');
        $this->assertStringNotContainsString('passwd', $key);
        $this->assertStringNotContainsString('..', $key);
        $this->assertStringStartsWith('local/originals/', $key);
        $this->assertStringNotContainsString('public/evil', $key);
    }

    public function test_unknown_catalogue_type_and_bad_role_are_rejected(): void
    {
        $this->getJson('/api/v1/catalogue/wizards')->assertNotFound();
        $super = $this->user(Role::SuperAdmin->value);
        $target = $this->user();

        $this->actingAs($super)
            ->postJson("/api/v1/admin/users/{$target->getKey()}/roles", ['role' => 'emperor'])
            ->assertStatus(422);
    }
}
