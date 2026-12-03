<?php

declare(strict_types=1);

namespace Tests\Feature\Api\V1;

use App\Enums\Role;
use App\Models\Artist;
use App\Models\Media;
use App\Models\Organisation;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CatalogueTest extends TestCase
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

    public function test_guest_can_list_and_search_entities(): void
    {
        Artist::factory()->create(['name' => 'Worship Team']);
        Artist::factory()->create(['name' => 'Praise Group']);

        $this->getJson('/api/v1/catalogue/artists')
            ->assertOk()
            ->assertJsonPath('data.0.name', 'Worship Team');

        $this->getJson('/api/v1/catalogue/artists?q=worship')
            ->assertOk()
            ->assertJsonCount(1, 'data');
    }

    public function test_only_admin_can_create_and_update_catalogue_entities(): void
    {
        $user = $this->actingAsRole(Role::User->value);

        $this->actingAs($user)
            ->postJson('/api/v1/catalogue/artists', ['name' => 'No Permission'])
            ->assertForbidden();

        $admin = $this->actingAsRole(Role::Admin->value);

        $created = $this->actingAs($admin)
            ->postJson('/api/v1/catalogue/artists', ['name' => 'Grace Ministries'])
            ->assertCreated();

        $id = $created->json('data.id');
        $this->assertSame('grace ministries', Artist::findOrFail($id)->normalized_name);

        $this->actingAs($admin)
            ->patchJson("/api/v1/catalogue/artists/{$id}", ['name' => 'Grace Ministry'])
            ->assertOk()
            ->assertJsonPath('data.name', 'Grace Ministry');
    }

    public function test_aliases_are_normalized_and_searchable(): void
    {
        $artist = Artist::factory()->create(['name' => 'Shepherd Ministries']);
        $admin = $this->actingAsRole(Role::Admin->value);

        $this->actingAs($admin)
            ->postJson("/api/v1/catalogue/artists/{$artist->getKey()}/aliases", [
                'alias' => 'Sheperd Ministries',
                'source' => 'administrator',
            ])
            ->assertCreated()
            ->assertJsonPath('data.normalized_alias', 'sheperd ministries');

        $this->getJson('/api/v1/catalogue/artists?q=sheperd')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $artist->getKey());
    }

    public function test_duplicate_candidates_are_suggested_but_never_auto_merged(): void
    {
        $existing = Artist::factory()->create(['name' => 'Shepherd Ministries']);
        $admin = $this->actingAsRole(Role::Admin->value);

        $response = $this->actingAs($admin)
            ->getJson('/api/v1/catalogue/artists/duplicates?q=Sheperd%20Ministries')
            ->assertOk();

        $this->assertSame($existing->getKey(), $response->json('data.0.entity.id'));
        $this->assertArrayHasKey('score', $response->json('data.0'));
        $this->assertSame(1, Artist::query()->count(), 'Suggestions must not create or merge records');
    }

    public function test_duplicate_lookup_requires_authentication(): void
    {
        $this->getJson('/api/v1/catalogue/artists/duplicates?q=shepherd')->assertUnauthorized();
    }

    public function test_one_artist_can_be_linked_to_many_media_and_vice_versa(): void
    {
        $admin = $this->actingAsRole(Role::Admin->value);
        $artist = Artist::factory()->create();
        $organisation = Organisation::factory()->create();
        $mediaA = Media::factory()->create();
        $mediaB = Media::factory()->create();

        foreach ([$mediaA, $mediaB] as $media) {
            $this->actingAs($admin)
                ->postJson("/api/v1/media/{$media->getKey()}/links/artists", [
                    'entity_id' => $artist->getKey(),
                    'contribution_role' => 'performer',
                    'display_order' => 1,
                ])
                ->assertCreated();
        }

        $this->assertSame(2, $artist->fresh()->media()->count());
        $this->assertSame('performer', $mediaA->fresh()->artists()->first()->pivot->contribution_role);
        $this->assertSame(1, $mediaB->fresh()->artists()->count());

        $this->actingAs($admin)
            ->postJson("/api/v1/media/{$mediaA->getKey()}/links/organisations", [
                'entity_id' => $organisation->getKey(),
            ])
            ->assertCreated();
        $this->assertSame(1, $mediaA->fresh()->organisations()->count());
    }

    public function test_linking_media_requires_manage_catalogue_permission(): void
    {
        $user = $this->actingAsRole(Role::User->value);
        $media = Media::factory()->create();
        $artist = Artist::factory()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/media/{$media->getKey()}/links/artists", ['entity_id' => $artist->getKey()])
            ->assertForbidden();

        $this->assertSame(0, $media->fresh()->artists()->count());
    }

    public function test_unknown_catalogue_type_returns_404(): void
    {
        $this->getJson('/api/v1/catalogue/wizards')->assertNotFound();
    }

    public function test_unknown_relation_returns_404(): void
    {
        $admin = $this->actingAsRole(Role::Admin->value);
        $media = Media::factory()->create();

        $this->actingAs($admin)
            ->postJson("/api/v1/media/{$media->getKey()}/links/spells", ['entity_id' => $media->getKey()])
            ->assertNotFound();
    }
}
