<?php

declare(strict_types=1);

namespace Tests\Feature\Moderation;

use App\Enums\AssetType;
use App\Enums\PublicationStatus;
use App\Enums\Role;
use App\Models\ContentReport;
use App\Models\Media;
use App\Models\MediaAsset;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Str;
use Tests\TestCase;

class TakedownTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config()->set('uploads.storage_adapter', 'fake');
        $this->seed(RolePermissionSeeder::class);
    }

    private function admin(): User
    {
        $user = User::factory()->create();
        $user->assignRole(Role::Admin->value);

        return $user;
    }

    public function test_takedown_removes_media_from_public_api_search_and_playback(): void
    {
        $media = Media::factory()->published()->create();
        MediaAsset::factory()->create([
            'media_id' => $media->getKey(),
            'asset_type' => AssetType::AudioRendition,
            'object_key' => 'packages/v1/audio-64.mp4',
            'status' => 'succeeded',
        ]);
        // public before takedown
        $this->getJson("/api/v1/media/{$media->getKey()}")->assertOk();

        $this->actingAs($this->admin())
            ->postJson("/api/v1/admin/media/{$media->getKey()}/takedown", ['reason' => 'Copyright complaint'])
            ->assertOk();

        $this->assertSame(PublicationStatus::Unpublished, $media->fresh()->publication_status);

        // Public API hides it
        Auth::forgetGuards();
        $this->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();
        // Playback unavailable
        $this->getJson("/api/v1/media/{$media->getKey()}/playback")->assertStatus(409);
        // Search unpublish event recorded
        $this->assertDatabaseHas('search_index_outbox', ['event_type' => 'media.unpublished', 'aggregate_id' => $media->getKey()]);
        // Privileged action audited
        $this->assertDatabaseHas('admin_audit_logs', ['action' => 'media.takedown', 'target_id' => $media->getKey()]);
    }

    public function test_takedown_requires_admin_and_reason(): void
    {
        $media = Media::factory()->published()->create();
        $user = User::factory()->create();
        $user->assignRole(Role::User->value);

        $this->actingAs($user)
            ->postJson("/api/v1/admin/media/{$media->getKey()}/takedown", ['reason' => 'not allowed'])
            ->assertForbidden();

        $this->actingAs($this->admin())
            ->postJson("/api/v1/admin/media/{$media->getKey()}/takedown", ['reason' => 'ab'])
            ->assertStatus(422);
    }

    public function test_any_authenticated_user_can_report_and_admin_can_resolve(): void
    {
        $media = Media::factory()->published()->create();
        $user = User::factory()->create();
        $user->assignRole(Role::User->value);

        $this->actingAs($user)->postJson('/api/v1/reports', [
            'target_type' => 'media',
            'target_id' => $media->getKey(),
            'reason' => 'copyright',
            'detail' => 'Not my song',
        ])->assertCreated();

        $this->assertDatabaseHas('content_reports', ['status' => 'open', 'reason' => 'copyright']);

        $this->actingAs($this->admin())
            ->getJson('/api/v1/admin/reports')
            ->assertOk()->assertJsonCount(1, 'data');

        $report = ContentReport::query()->firstOrFail();
        $this->actingAs($this->admin())
            ->postJson("/api/v1/admin/reports/{$report->getKey()}/resolve")
            ->assertOk();
        $this->assertSame('resolved', $report->fresh()->status);
        $this->assertDatabaseHas('admin_audit_logs', ['action' => 'report.resolve']);
    }

    public function test_report_requires_authentication(): void
    {
        $this->postJson('/api/v1/reports', ['target_type' => 'media', 'target_id' => Str::ulid()->toBase32(), 'reason' => 'x'])
            ->assertUnauthorized();
    }
}
