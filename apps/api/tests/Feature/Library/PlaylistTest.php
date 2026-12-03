<?php

declare(strict_types=1);

namespace Tests\Feature\Library;

use App\Enums\PublicationStatus;
use App\Models\Media;
use App\Models\Playlist;
use App\Models\PlaylistItem;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PlaylistTest extends TestCase
{
    use RefreshDatabase;

    private function user(): User
    {
        return User::factory()->create();
    }

    public function test_user_can_create_edit_and_delete_own_playlist(): void
    {
        $user = $this->user();

        $created = $this->actingAs($user)
            ->postJson('/api/v1/playlists', ['title' => 'Favorites'])
            ->assertCreated()
            ->json('data.id');

        $this->actingAs($user)
            ->patchJson("/api/v1/playlists/{$created}", ['title' => 'Renamed', 'visibility' => 'public'])
            ->assertOk()
            ->assertJsonPath('data.title', 'Renamed')
            ->assertJsonPath('data.visibility', 'public');

        $this->actingAs($user)->deleteJson("/api/v1/playlists/{$created}")->assertOk();
        $this->assertDatabaseMissing('playlists', ['id' => $created]);
    }

    public function test_other_user_cannot_edit_private_playlist(): void
    {
        $owner = $this->user();
        $other = $this->user();
        $playlist = Playlist::factory()->create(['user_id' => $owner->getKey()]);

        $this->actingAs($other)
            ->patchJson("/api/v1/playlists/{$playlist->getKey()}", ['title' => 'Stolen'])
            ->assertForbidden();
    }

    public function test_items_are_ordered_and_reorder_is_atomic(): void
    {
        $user = $this->user();
        $playlist = Playlist::factory()->create(['user_id' => $user->getKey()]);
        $a = Media::factory()->published()->create();
        $b = Media::factory()->published()->create();
        $c = Media::factory()->published()->create();

        foreach ([$a, $b, $c] as $media) {
            $this->actingAs($user)
                ->postJson("/api/v1/playlists/{$playlist->getKey()}/items", ['media_id' => $media->getKey()])
                ->assertOk();
        }

        $ordered = $playlist->items()->orderBy('position')->pluck('media_id')->all();
        $this->assertSame([$a->getKey(), $b->getKey(), $c->getKey()], $ordered);

        $reversed = array_reverse($playlist->items()->orderBy('position')->pluck('id')->all());
        $this->actingAs($user)
            ->postJson("/api/v1/playlists/{$playlist->getKey()}/reorder", ['item_ids' => $reversed])
            ->assertOk()
            ->assertJsonPath('data.items.0.media_id', $c->getKey());

        $this->assertSame($reversed, $playlist->items()->orderBy('position')->pluck('id')->all());
    }

    public function test_reorder_rejects_foreign_item_ids(): void
    {
        $user = $this->user();
        $playlist = Playlist::factory()->create(['user_id' => $user->getKey()]);
        $item = PlaylistItem::factory()->create();

        $this->actingAs($user)
            ->postJson("/api/v1/playlists/{$playlist->getKey()}/reorder", ['item_ids' => [$item->getKey()]])
            ->assertStatus(422);
    }

    public function test_cannot_add_unpublished_media_owned_by_another_user(): void
    {
        $user = $this->user();
        $playlist = Playlist::factory()->create(['user_id' => $user->getKey()]);
        $private = Media::factory()->create(['publication_status' => PublicationStatus::Draft]);

        $this->actingAs($user)
            ->postJson("/api/v1/playlists/{$playlist->getKey()}/items", ['media_id' => $private->getKey()])
            ->assertStatus(422);
    }
}
