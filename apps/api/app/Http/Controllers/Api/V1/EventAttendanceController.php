<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Event;
use App\Models\EventAttendee;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class EventAttendanceController extends Controller
{
    public function show(Request $request, Event $event): JsonResponse
    {
        return response()->json(['data' => [
            'attending' => $event->isAttending($request->user()?->getKey()),
            'attendee_count' => $event->attendeeCount(),
        ]]);
    }

    public function join(Request $request, Event $event): JsonResponse
    {
        $data = $request->validate([
            'status' => ['sometimes', 'string', 'in:going,interested'],
        ]);

        EventAttendee::query()->updateOrCreate(
            ['event_id' => $event->getKey(), 'user_id' => $request->user()->getKey()],
            ['status' => $data['status'] ?? 'going'],
        );

        return response()->json(['data' => [
            'attending' => true,
            'attendee_count' => $event->attendeeCount(),
        ]]);
    }

    public function leave(Request $request, Event $event): JsonResponse
    {
        EventAttendee::query()
            ->where('event_id', $event->getKey())
            ->where('user_id', $request->user()->getKey())
            ->delete();

        return response()->json(['data' => [
            'attending' => false,
            'attendee_count' => $event->attendeeCount(),
        ]]);
    }
}
