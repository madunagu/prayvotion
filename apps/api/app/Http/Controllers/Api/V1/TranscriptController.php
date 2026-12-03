<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\TranscriptResource;
use App\Models\Media;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TranscriptController extends Controller
{
    /**
     * Returns the current transcript with segments in a bounded time window around
     * the playback position — never an unbounded long-form payload (plan §7.5).
     */
    public function show(Request $request, Media $media): JsonResponse
    {
        $this->authorize('view', $media);

        $data = $request->validate([
            'from_ms' => ['sometimes', 'integer', 'min:0'],
            'to_ms' => ['sometimes', 'integer', 'min:0'],
            'limit' => ['sometimes', 'integer', 'min:1', 'max:500'],
        ]);

        /** @var Transcript $transcript */
        $transcript = $media->transcripts()->where('is_current', true)->firstOrFail();
        $from = (int) ($data['from_ms'] ?? 0);
        $to = (int) ($data['to_ms'] ?? $from + 30_000);
        $limit = (int) ($data['limit'] ?? 200);

        if ($to <= $from) {
            $to = $from + 30_000;
        }

        /** @var Collection<int, TranscriptSegment> $segments */
        $segments = $transcript->segments()
            ->where('start_ms', '<', $to)
            ->where('end_ms', '>', $from)
            ->orderBy('sequence')
            ->limit($limit)
            ->get();

        return response()->json(['data' => [
            ...(new TranscriptResource($transcript))->toArray($request),
            'segments' => $segments->map(static fn ($segment): array => [
                'id' => $segment->getKey(),
                'sequence' => $segment->sequence,
                'start_ms' => $segment->start_ms,
                'end_ms' => $segment->end_ms,
                'text' => $segment->text,
                'segment_type' => $segment->segment_type->value,
                'confidence' => $segment->confidence,
                'is_machine_generated' => $transcript->isMachineGenerated(),
            ]),
        ]]);
    }
}
