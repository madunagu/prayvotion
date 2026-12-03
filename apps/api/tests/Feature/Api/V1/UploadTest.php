<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Domain\Uploads\Actions\ExpireStaleUploads;
use App\Domain\Uploads\Adapters\FakeStorageAdapter;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\Role;
use App\Enums\UploadState;
use App\Models\UploadSession;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class UploadTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config()->set('uploads.storage_adapter', 'fake');
        $this->seed(RolePermissionSeeder::class);
    }

    private function user(string $role = Role::User->value): User
    {
        $user = User::factory()->create();
        $user->assignRole($role);

        return $user;
    }

    /** @param array<string, mixed> $overrides */
    private function claim(array $overrides = []): array
    {
        return array_merge([
            'idempotency_key' => fake()->unique()->uuid(),
            'type' => 'audio',
            'original_filename' => 'sermon.mp3',
            'mime' => 'audio/mpeg',
            'size' => 1000,
        ], $overrides);
    }

    private function storage(): FakeStorageAdapter
    {
        /** @var FakeStorageAdapter $storage */
        $storage = app(StorageAdapter::class);

        return $storage;
    }

    public function test_create_upload_returns_opaque_object_key_and_instructions(): void
    {
        $user = $this->user();

        $response = $this->actingAs($user)
            ->postJson('/api/v1/uploads', $this->claim())
            ->assertCreated();

        $key = $response->json('data.object_key');
        $this->assertStringStartsWith('local/originals/', $key);
        $this->assertStringNotContainsString('sermon.mp3', $key);
        $this->assertSame(UploadState::Created->value, $response->json('data.state'));
        $this->assertDatabaseHas('upload_sessions', ['owner_id' => $user->getKey(), 'object_key' => $key]);
    }

    public function test_create_upload_is_idempotent(): void
    {
        $user = $this->user();
        $claim = $this->claim();

        $first = $this->actingAs($user)->postJson('/api/v1/uploads', $claim)->assertCreated()->json('data.id');
        $second = $this->actingAs($user)->postJson('/api/v1/uploads', $claim)->assertCreated()->json('data.id');

        $this->assertSame($first, $second);
        $this->assertDatabaseCount('upload_sessions', 1);
    }

    public function test_upload_creation_validates_input_and_rejects_unsupported_types(): void
    {
        $user = $this->user();

        $this->actingAs($user)->postJson('/api/v1/uploads', $this->claim(['mime' => 'application/x-php']))
            ->assertStatus(422);
        $this->actingAs($user)->postJson('/api/v1/uploads', $this->claim(['size' => 0]))
            ->assertStatus(422);
        $this->actingAs($user)->postJson('/api/v1/uploads', $this->claim(['type' => 'document']))
            ->assertStatus(422);
    }

    public function test_client_cannot_set_approval_or_storage_fields(): void
    {
        $user = $this->user();

        $this->actingAs($user)->postJson('/api/v1/uploads', $this->claim([
            'publication_status' => 'published',
            'object_key' => 'public/evil.mp3',
            'state' => 'completed',
        ]))->assertCreated();

        $upload = UploadSession::query()->firstOrFail();
        $this->assertSame(UploadState::Created, $upload->state);
        $this->assertStringStartsWith('local/originals/', $upload->object_key);
        $this->assertNull($upload->verified_object_key);
    }

    public function test_only_owner_can_access_own_upload(): void
    {
        $owner = $this->user();
        $other = $this->user();
        $upload = UploadSession::factory()->create(['owner_id' => $owner->getKey()]);

        $this->actingAs($other)->getJson("/api/v1/uploads/{$upload->getKey()}")->assertNotFound();
        $this->actingAs($owner)->getJson("/api/v1/uploads/{$upload->getKey()}")->assertOk();
    }

    public function test_signing_returns_short_lived_part_urls_and_bounded_batch(): void
    {
        $user = $this->user();
        $upload = UploadSession::factory()->create([
            'owner_id' => $user->getKey(),
            'multipart_upload_id' => 'mpu-123',
            'total_parts' => 3,
        ]);

        $response = $this->actingAs($user)
            ->postJson("/api/v1/uploads/{$upload->getKey()}/sign", ['from_part' => 2, 'count' => 50])
            ->assertOk();

        $this->assertSame([2, 3], array_map('intval', array_keys($response->json('data.part_urls'))));
        $this->assertSame(UploadState::Uploading, $upload->fresh()->state);
        $urls = $response->json('data.part_urls');
        $this->assertStringContainsString('expires=', reset($urls));
    }

    public function test_reconcile_returns_authoritative_state(): void
    {
        $user = $this->user();
        $upload = UploadSession::factory()->create([
            'owner_id' => $user->getKey(),
            'completed_parts' => [['part_number' => 1, 'etag' => 'etag-1']],
            'total_parts' => 2,
        ]);

        $response = $this->actingAs($user)
            ->getJson("/api/v1/uploads/{$upload->getKey()}/state")
            ->assertOk();

        $this->assertSame(2, $response->json('data.total_parts'));
        $this->assertSame(1, $response->json('data.completed_parts.0.part_number'));
    }

    public function test_completion_verifies_size_and_checksum_and_is_idempotent(): void
    {
        $user = $this->user();
        $claim = $this->claim(['checksum' => hash('sha256', 'verified-bytes')]);
        $created = $this->actingAs($user)->postJson('/api/v1/uploads', $claim)->assertCreated()->json('data');
        $upload = UploadSession::findOrFail($created['id']);

        $this->storage()->seedObject($upload->object_key, 1000, hash('sha256', 'verified-bytes'));
        $parts = [['part_number' => 1, 'etag' => 'part-etag']];

        $this->actingAs($user)
            ->postJson("/api/v1/uploads/{$upload->getKey()}/complete", ['parts' => $parts])
            ->assertOk()
            ->assertJsonPath('data.state', UploadState::Completed->value);

        // Replaying completion is a no-op.
        $this->actingAs($user)
            ->postJson("/api/v1/uploads/{$upload->getKey()}/complete", ['parts' => $parts])
            ->assertOk()
            ->assertJsonPath('data.state', UploadState::Completed->value);

        $this->assertSame($upload->object_key, $upload->fresh()->verified_object_key);
        $this->assertDatabaseHas('upload_audit_logs', [
            'upload_id' => $upload->getKey(),
            'action' => 'upload.completed',
        ]);
    }

    public function test_completion_rejects_size_mismatch(): void
    {
        $user = $this->user();
        $claim = $this->claim();
        $created = $this->actingAs($user)->postJson('/api/v1/uploads', $claim)->assertCreated()->json('data');
        $upload = UploadSession::findOrFail($created['id']);

        $this->storage()->seedObject($upload->object_key, 999, 'any');

        $this->actingAs($user)
            ->postJson("/api/v1/uploads/{$upload->getKey()}/complete", [
                'parts' => [['part_number' => 1, 'etag' => 'part-etag']],
            ])
            ->assertStatus(500);

        $this->assertSame(UploadState::Failed, $upload->fresh()->state);
        $this->assertSame('size_mismatch', $upload->fresh()->failure_code);
    }

    public function test_completion_rejects_incomplete_part_list(): void
    {
        $user = $this->user();
        $upload = UploadSession::factory()->create([
            'owner_id' => $user->getKey(),
            'total_parts' => 3,
        ]);

        $this->actingAs($user)
            ->postJson("/api/v1/uploads/{$upload->getKey()}/complete", [
                'parts' => [['part_number' => 1, 'etag' => 'e']],
            ])
            ->assertStatus(500);
    }

    public function test_cancel_aborts_and_expired_cleanup_leaves_completed_originals(): void
    {
        $user = $this->user();
        $upload = UploadSession::factory()->create([
            'owner_id' => $user->getKey(),
            'multipart_upload_id' => 'mpu-123',
        ]);

        $this->actingAs($user)->deleteJson("/api/v1/uploads/{$upload->getKey()}")->assertOk();
        $this->assertSame(UploadState::Cancelled, $upload->fresh()->state);

        $completed = UploadSession::factory()->create([
            'owner_id' => $user->getKey(),
            'state' => UploadState::Completed,
            'expires_at' => now()->subDay(),
            'verified_object_key' => 'local/originals/keep.mp3',
        ]);

        $count = app(ExpireStaleUploads::class)->execute();
        $this->assertSame(0, $count);
        $this->assertSame(UploadState::Completed, $completed->fresh()->state);
        $this->assertNotNull($completed->fresh()->verified_object_key);
    }

    public function test_preview_is_private_to_owner_or_reviewer(): void
    {
        $owner = $this->user();
        $other = $this->user();
        $reviewer = $this->user(Role::Admin->value);
        $upload = UploadSession::factory()->create([
            'owner_id' => $owner->getKey(),
            'verified_object_key' => 'local/originals/preview.mp3',
        ]);

        $this->actingAs($other)->postJson("/api/v1/uploads/{$upload->getKey()}/preview")->assertNotFound();
        $this->actingAs($owner)->postJson("/api/v1/uploads/{$upload->getKey()}/preview")
            ->assertOk()->assertJsonStructure(['data' => ['url', 'expires_in']]);
        $this->actingAs($reviewer)->postJson("/api/v1/uploads/{$upload->getKey()}/preview")->assertOk();
    }

    public function test_concurrency_limit_is_enforced(): void
    {
        $user = $this->user();
        config()->set('uploads.max_concurrent_uploads', 1);

        UploadSession::factory()->create([
            'owner_id' => $user->getKey(),
            'state' => UploadState::Uploading,
            'expires_at' => now()->addHour(),
        ]);

        $this->actingAs($user)->postJson('/api/v1/uploads', $this->claim())
            ->assertStatus(500);
    }
}
