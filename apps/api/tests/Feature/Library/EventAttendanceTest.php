<?php

declare(strict_types=1);

namespace Tests\Feature\Library;

use App\Models\Artist;
use App\Models\Event;
use App\Models\EventAttendee;
use App\Models\Organisation;
use App\Models\User;
use App\Models\Venue;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class EventAttendanceTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(RolePermissionSeeder::class);
    }

    public function test_user_can_join_and_leave_event(): void
    {
        $user = User::factory()->create();
        $event = Event::factory()->create();
        $user->assignRole('user');

        $this->actingAs($user)
            ->postJson("/api/v1/events/{$event->getKey()}/attendance")
            ->assertOk()
            ->assertJsonPath('data.attending', true)
            ->assertJsonPath('data.attendee_count', 1);

        $this->assertDatabaseHas('event_attendees', [
            'event_id' => $event->getKey(),
            'user_id' => $user->getKey(),
            'status' => 'going',
        ]);

        $this->actingAs($user)
            ->postJson("/api/v1/events/{$event->getKey()}/attendance", ['status' => 'interested'])
            ->assertOk();
        $this->assertSame(1, EventAttendee::query()->count(), 'joining is idempotent');

        $this->actingAs($user)
            ->deleteJson("/api/v1/events/{$event->getKey()}/attendance")
            ->assertOk()
            ->assertJsonPath('data.attending', false)
            ->assertJsonPath('data.attendee_count', 0);
    }

    public function test_event_detail_shows_attendance(): void
    {
        $user = User::factory()->create();
        $venue = Venue::factory()->create([
            'name' => 'Grace Hall',
            'address' => '12 Chapel Street',
        ]);
        $event = Event::factory()->create(['venue_id' => $venue->getKey()]);
        $user->assignRole('user');
        EventAttendee::factory()->create([
            'event_id' => $event->getKey(),
            'user_id' => $user->getKey(),
        ]);
        $event->organisations()->attach(
            Organisation::factory()->create(['name' => 'Ruach Church']),
            ['role' => 'host'],
        );
        $event->artists()->attach(
            Artist::factory()->create(['name' => 'Theophilus Sunday']),
            ['role' => 'headliner'],
        );

        $this->actingAs($user)
            ->getJson("/api/v1/events/{$event->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.attending', true)
            ->assertJsonPath('data.attendee_count', 1)
            ->assertJsonPath('data.attendees.0.name', $user->name)
            ->assertJsonPath('data.venue.name', 'Grace Hall')
            ->assertJsonPath('data.venue.address', '12 Chapel Street')
            ->assertJsonPath('data.organisations.0.name', 'Ruach Church')
            ->assertJsonPath('data.organisations.0.role', 'host')
            ->assertJsonPath('data.artists.0.name', 'Theophilus Sunday')
            ->assertJsonPath('data.artists.0.role', 'headliner')
            ->assertJsonPath('data.images', []);
    }
}
