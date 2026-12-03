<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Enums\EditorialState;
use App\Enums\PublicationStatus;
use App\Enums\Role;
use App\Models\Artist;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\SearchIndexOutbox;
use App\Models\SubmissionReview;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Auth;
use Tests\TestCase;

class SubmissionWorkflowTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    private function user(string $role = Role::User->value): User
    {
        $user = User::factory()->create();
        $user->assignRole($role);

        return $user;
    }

    /** Clear in-process auth guards so a subsequent request is truly a guest. */
    private function asGuest(): void
    {
        Auth::forgetGuards();
    }

    /** @return array{0: User, 1: Media, 2: MediaSubmission} */
    private function readySubmission(): array
    {
        $owner = $this->user();
        $media = Media::factory()->create(['owner_id' => $owner->getKey()]);
        $submission = MediaSubmission::factory()->create([
            'media_id' => $media->getKey(),
            'owner_id' => $owner->getKey(),
            'editorial_status' => EditorialState::ReadyForSubmission,
            'rights_confirmed' => true,
            'metadata_snapshot' => [
                'extracted' => ['title' => 'Raw title'],
                'machine_suggestions' => ['artist' => 'Machine guess'],
                'user_confirmed' => ['title' => 'Confirmed Title'],
            ],
        ]);

        return [$owner, $media, $submission];
    }

    public function test_owner_can_edit_draft_with_provenance_and_link_entities(): void
    {
        [$owner, , $submission] = $this->readySubmission();
        $artist = Artist::factory()->create();

        $this->actingAs($owner)
            ->patchJson("/api/v1/submissions/{$submission->getKey()}", [
                'confirmed' => ['title' => 'Edited Title', 'language' => 'en'],
                'entities' => [[
                    'entity_type' => 'artists',
                    'entity_id' => $artist->getKey(),
                    'suggested_name' => $artist->name,
                ]],
                'rights_confirmed' => true,
                'rights_type' => 'original',
            ])
            ->assertOk()
            ->assertJsonPath('data.metadata.user_confirmed.title', 'Edited Title')
            ->assertJsonPath('data.editorial_status', EditorialState::ReadyForSubmission->value);

        // Machine suggestion is preserved separately, never overwritten.
        $this->assertSame('Machine guess', $submission->fresh()->metadata_snapshot['machine_suggestions']['artist']);
        $this->assertDatabaseHas('metadata_extractions', [
            'submission_id' => $submission->getKey(),
            'provenance' => 'user_confirmed',
            'field' => 'title',
        ]);
        $this->assertDatabaseHas('submission_entity_candidates', [
            'submission_id' => $submission->getKey(),
            'status' => 'confirmed',
        ]);
    }

    public function test_pending_media_is_private_until_approval(): void
    {
        [$owner, $media, $submission] = $this->readySubmission();
        $stranger = $this->user();

        // Still draft: public endpoint denies.
        $this->asGuest();
        $this->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();
        $this->actingAs($stranger)->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();

        $this->actingAs($owner)
            ->postJson("/api/v1/submissions/{$submission->getKey()}/submit")
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::PendingApproval->value);

        // Pending approval: still private.
        $this->asGuest();
        $this->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();
        $this->actingAs($stranger)->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();
    }

    public function test_approval_publishes_media_and_writes_outbox_atomically(): void
    {
        [$owner, $media, $submission] = $this->readySubmission();
        $this->actingAs($owner)->postJson("/api/v1/submissions/{$submission->getKey()}/submit")->assertOk();

        $admin = $this->user(Role::Admin->value);
        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/approve")
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::Approved->value)
            ->assertJsonPath('data.is_publicly_visible', true);

        $this->assertSame(PublicationStatus::Published, $media->fresh()->publication_status);
        $this->asGuest();
        $this->getJson("/api/v1/media/{$media->getKey()}")->assertOk()->assertJsonPath('data.is_public', true);

        $this->assertDatabaseHas('search_index_outbox', [
            'event_type' => 'media.published',
            'aggregate_type' => 'media',
            'aggregate_id' => $media->getKey(),
            'status' => 'pending',
        ]);
        $this->assertDatabaseHas('submission_reviews', [
            'submission_id' => $submission->getKey(),
            'reviewer_id' => $admin->getKey(),
            'decision' => 'approve',
        ]);
    }

    public function test_admin_cannot_approve_own_submission(): void
    {
        $admin = $this->user(Role::Admin->value);
        $media = Media::factory()->create(['owner_id' => $admin->getKey()]);
        $submission = MediaSubmission::factory()->create([
            'media_id' => $media->getKey(),
            'owner_id' => $admin->getKey(),
            'editorial_status' => EditorialState::PendingApproval,
            'rights_confirmed' => true,
            'metadata_snapshot' => ['user_confirmed' => ['title' => 'Mine']],
        ]);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/approve")
            ->assertStatus(422);

        $this->assertSame(EditorialState::PendingApproval, $submission->fresh()->editorial_status);
        $this->assertSame(PublicationStatus::Draft, $media->fresh()->publication_status);
        $this->assertSame(0, SubmissionReview::query()->count());
    }

    public function test_plain_user_cannot_access_admin_review_queue(): void
    {
        $user = $this->user();
        $this->actingAs($user)->getJson('/api/v1/admin/reviews')->assertForbidden();
        $this->assertSame(0, SearchIndexOutbox::query()->count());
    }

    public function test_rejection_requires_reason_and_never_exposes_media(): void
    {
        [$owner, $media, $submission] = $this->readySubmission();
        $this->actingAs($owner)->postJson("/api/v1/submissions/{$submission->getKey()}/submit")->assertOk();
        $admin = $this->user(Role::Admin->value);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/reject", ['reason' => 'ab'])
            ->assertStatus(422);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/reject", ['reason' => 'Copyright concern'])
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::Rejected->value);

        $this->assertSame(PublicationStatus::Draft, $media->fresh()->publication_status);
        $this->asGuest();
        $this->getJson("/api/v1/media/{$media->getKey()}")->assertForbidden();
        $this->assertSame(0, SearchIndexOutbox::query()->count());
    }

    public function test_revision_request_requires_reason_and_allows_resubmission(): void
    {
        [$owner, $media, $submission] = $this->readySubmission();
        $this->actingAs($owner)->postJson("/api/v1/submissions/{$submission->getKey()}/submit")->assertOk();
        $admin = $this->user(Role::Admin->value);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/request-revision", [])
            ->assertStatus(422);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/request-revision", ['reason' => 'Add the event date'])
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::NeedsRevision->value)
            ->assertJsonPath('data.rejection_reason', 'Add the event date');

        $this->assertDatabaseHas('submission_revision_requests', [
            'submission_id' => $submission->getKey(),
            'reason' => 'Add the event date',
        ]);
        $this->assertSame(PublicationStatus::Draft, $media->fresh()->publication_status);

        // Resubmit via edit + submit, no re-upload, same submission id.
        $this->actingAs($owner)
            ->patchJson("/api/v1/submissions/{$submission->getKey()}", [
                'confirmed' => ['title' => 'Revised Title', 'event_date' => '2026-12-24'],
            ])
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::ReadyForSubmission->value);
        $this->actingAs($owner)
            ->postJson("/api/v1/submissions/{$submission->getKey()}/submit")
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::PendingApproval->value);

        $this->assertSame(1, MediaSubmission::query()->count());
    }

    public function test_client_cannot_set_approval_or_status_fields(): void
    {
        [, , $submission] = $this->readySubmission();
        $owner = $submission->owner;

        $this->actingAs($owner)
            ->patchJson("/api/v1/submissions/{$submission->getKey()}", [
                'editorial_status' => 'approved',
                'publication_status' => 'published',
                'reviewed_by' => 'x',
                'confirmed' => ['title' => 'Safe'],
            ])
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::ReadyForSubmission->value);

        $this->assertSame(EditorialState::ReadyForSubmission, $submission->fresh()->editorial_status);
    }

    public function test_owner_can_withdraw_pending_submission(): void
    {
        [$owner, , $submission] = $this->readySubmission();
        $this->actingAs($owner)->postJson("/api/v1/submissions/{$submission->getKey()}/submit")->assertOk();

        $this->actingAs($owner)
            ->postJson("/api/v1/submissions/{$submission->getKey()}/withdraw")
            ->assertOk()
            ->assertJsonPath('data.editorial_status', EditorialState::Withdrawn->value);
    }

    public function test_review_history_is_immutable(): void
    {
        [$owner, $media, $submission] = $this->readySubmission();
        $this->actingAs($owner)->postJson("/api/v1/submissions/{$submission->getKey()}/submit")->assertOk();
        $admin = $this->user(Role::Admin->value);

        $this->actingAs($admin)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/request-revision", ['reason' => 'Please add location'])
            ->assertOk();

        $this->assertSame(1, SubmissionReview::query()->count());
        $review = SubmissionReview::query()->firstOrFail();
        $this->assertSame('request_revision', $review->decision->value);
        $this->assertSame('Please add location', $review->reason);
        $this->assertNull($review->updated_at, 'Review records are append-only');
    }
}
