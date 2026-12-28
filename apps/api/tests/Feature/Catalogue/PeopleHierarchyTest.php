<?php

declare(strict_types=1);

namespace Tests\Feature\Catalogue;

use App\Enums\EditorialState;
use App\Enums\Permission;
use App\Enums\PublicationStatus;
use App\Models\Artist;
use App\Models\Event;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\Organisation;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

final class PeopleHierarchyTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    private function catalogueManager(): User
    {
        $user = User::factory()->create();
        $user->givePermissionTo(Permission::ManageCatalogue->value);

        return $user;
    }

    private function reviewer(): User
    {
        $user = User::factory()->create();
        $user->givePermissionTo(Permission::ReviewSubmissions->value);
        $user->givePermissionTo(Permission::ApproveSubmissions->value);

        return $user;
    }

    public function test_minister_profile_aggregates_media_events_and_church_teams_ordered(): void
    {
        $artist = Artist::factory()->create(['name' => 'Ada Minister']);
        $other = Artist::factory()->create(['name' => 'Second Minister']);
        $mediaA = Media::factory()->published()->create(['title' => 'Song A']);
        $mediaB = Media::factory()->published()->create(['title' => 'Song B']);
        $draft = Media::factory()->create(['title' => 'Draft Song', 'publication_status' => PublicationStatus::Draft]);

        // Ordered track credits: other first (order 0), artist second (order 1).
        $mediaA->artists()->attach($other->getKey(), ['contribution_role' => 'lead_vocalist', 'role_label' => 'Lead Vocalist', 'display_order' => 0]);
        $mediaA->artists()->attach($artist->getKey(), ['contribution_role' => 'backing_vocals', 'role_label' => 'Backing Vocals', 'display_order' => 1]);
        $mediaB->artists()->attach($artist->getKey(), ['contribution_role' => 'minister', 'role_label' => 'Minister', 'display_order' => 0]);
        $draft->artists()->attach($artist->getKey(), ['display_order' => 0]);

        $event = Event::factory()->create(['name' => 'Night of Worship']);
        $event->artists()->attach($artist->getKey(), ['role' => 'lead_worshipper', 'role_label' => 'Lead Worshipper', 'display_order' => 0]);

        $church = Organisation::factory()->create(['name' => 'Grace Assembly']);
        $church->artists()->attach($artist->getKey(), ['role' => 'worship_leader', 'role_label' => 'Worship Leader', 'display_order' => 0]);

        $response = $this->getJson("/api/v1/catalogue/artists/{$artist->getKey()}/profile")->assertOk();

        $response->assertJsonPath('data.name', 'Ada Minister')
            ->assertJsonPath('data.counts.media', 2)
            ->assertJsonPath('data.counts.events_featured', 1)
            ->assertJsonPath('data.counts.church_teams', 1)
            ->assertJsonPath('data.media.0.role_label', 'Minister'); // mediaB newest-first? either A or B first
        // Draft (unpublished) media must never leak into a public profile.
        $this->assertStringNotContainsString('Draft Song', $response->getContent());
    }

    public function test_event_detail_exposes_ordered_featured_list(): void
    {
        $a = Artist::factory()->create(['name' => 'First Featured']);
        $b = Artist::factory()->create(['name' => 'Second Featured']);
        $event = Event::factory()->create();
        $event->artists()->attach($b->getKey(), ['role' => 'vocalist', 'role_label' => 'Vocalist', 'display_order' => 1]);
        $event->artists()->attach($a->getKey(), ['role' => 'lead_worshipper', 'role_label' => 'Lead Worshipper', 'display_order' => 0]);

        $this->getJson("/api/v1/events/{$event->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.featured.0.name', 'First Featured')
            ->assertJsonPath('data.featured.0.role_label', 'Lead Worshipper')
            ->assertJsonPath('data.featured.1.name', 'Second Featured')
            ->assertJsonPath('data.artists.0.name', 'First Featured');
    }

    public function test_hierarchy_writes_require_catalogue_permission_and_preserve_order(): void
    {
        $manager = $this->catalogueManager();
        $a = Artist::factory()->create(['name' => 'A']);
        $b = Artist::factory()->create(['name' => 'B']);
        $church = Organisation::factory()->create();

        $this->actingAs($manager)
            ->putJson("/api/v1/organisations/{$church->getKey()}/artists/order", [
                'people' => [
                    ['artist_id' => $b->getKey(), 'role' => 'vocalist', 'role_label' => 'Vocalist'],
                    ['artist_id' => $a->getKey(), 'role' => 'worship_leader', 'role_label' => 'Worship Leader'],
                ],
            ])
            ->assertOk()
            ->assertJsonPath('data.0.name', 'B')
            ->assertJsonPath('data.1.role_label', 'Worship Leader');

        $this->actingAs(User::factory()->create())
            ->putJson("/api/v1/organisations/{$church->getKey()}/artists/order", ['people' => []])
            ->assertForbidden();
    }

    public function test_approval_applies_confirmed_hierarchy_atomically(): void
    {
        $owner = User::factory()->create();
        $reviewer = $this->reviewer();
        $artist = Artist::factory()->create(['name' => 'Credited Minister']);
        $other = Artist::factory()->create(['name' => 'Second Credit']);
        $media = Media::factory()->create([
            'owner_id' => $owner->getKey(),
            'title' => 'Draft Title',
            'publication_status' => PublicationStatus::Draft,
        ]);
        $submission = MediaSubmission::forceCreate([
            'media_id' => $media->getKey(),
            'owner_id' => $owner->getKey(),
            'editorial_status' => EditorialState::PendingApproval,
            'version_number' => 1,
            'metadata_snapshot' => [
                'extracted' => ['title' => 'Draft Title'],
                'machine_suggestions' => [],
                'user_confirmed' => ['title' => 'Draft Title'],
            ],
            'rights_confirmed' => true,
            'rights_type' => 'original_or_licensed',
            'submitted_at' => now(),
        ]);
        // Confirmed hierarchy in this order: other (0), artist (1).
        $submission->entityCandidates()->create([
            'entity_type' => 'artists', 'entity_id' => $other->getKey(),
            'role' => 'vocalist', 'role_label' => 'Vocalist', 'display_order' => 0,
            'suggested_name' => $other->name, 'status' => 'confirmed',
        ]);
        $submission->entityCandidates()->create([
            'entity_type' => 'artists', 'entity_id' => $artist->getKey(),
            'role' => 'lead_vocalist', 'role_label' => 'Lead Vocalist', 'display_order' => 1,
            'suggested_name' => $artist->name, 'status' => 'confirmed',
        ]);

        $this->actingAs($reviewer)
            ->postJson("/api/v1/admin/reviews/{$submission->getKey()}/approve")
            ->assertOk();

        $this->assertSame(PublicationStatus::Published, $media->fresh()->publication_status);
        $people = $media->fresh()->artists()->get();
        $this->assertCount(2, $people);
        $this->assertSame($other->name, $people[0]->name);
        $this->assertSame('Lead Vocalist', $people[1]->getAttribute('pivot')->getAttribute('role_label'));
    }
}
