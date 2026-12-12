<?php

declare(strict_types=1);

namespace Tests\Feature\Library;

use App\Models\Event;
use App\Models\EventAttendee;
use App\Models\User;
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
        $event = Event::factory()->create();
        $user->assignRole('user');
        EventAttendee::factory()->create([
            'event_id' => $event->getKey(),
            'user_id' => $user->getKey(),
        ]);

        $this->actingAs($user)
            ->getJson("/api/v1/events/{$event->getKey()}")
            ->assertOk()
            ->assertJsonPath('data.attending', true)
            ->assertJsonPath('data.attendee_count', 1);
    }
}
