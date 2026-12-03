<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Domain\Administration\Services\TakedownService;
use App\Domain\Identity\Services\AuditLogger;
use App\Http\Controllers\Controller;
use App\Models\ContentReport;
use App\Models\Media;
use App\Models\MediaProcessingStage;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ModerationController extends Controller
{
    public function __construct(
        private readonly TakedownService $takedown,
        private readonly AuditLogger $audit,
    ) {}

    // --- content reporting ---
    public function report(Request $request): JsonResponse
    {
        $data = $request->validate([
            'target_type' => ['required', 'string', 'max:60'],
            'target_id' => ['required', 'ulid'],
            'reason' => ['required', 'string', 'max:80'],
            'detail' => ['sometimes', 'nullable', 'string', 'max:2000'],
        ]);

        ContentReport::query()->create([
            ...$data,
            'reporter_id' => $request->user()->getKey(),
            'status' => 'open',
        ]);

        return response()->json(['message' => 'Report submitted.'], 201);
    }

    public function reports(Request $request)
    {
        $this->assertAdmin($request);

        return ContentReport::query()->where('status', 'open')->latest()->paginate(20);
    }

    public function resolveReport(Request $request, ContentReport $report, string $action): JsonResponse
    {
        $this->assertAdmin($request);
        if (! in_array($action, ['resolve', 'dismiss'], true)) {
            abort(422, 'Unknown action.');
        }

        $report->update([
            'status' => $action === 'resolve' ? 'resolved' : 'dismissed',
            'resolved_by' => $request->user()->getKey(),
            'resolved_at' => now(),
        ]);
        $this->audit->log($request->user(), 'report.'.$action, ContentReport::class, $report->getKey());

        return response()->json(['message' => 'Report updated.']);
    }

    // --- takedown / moderation ---
    public function takedown(Request $request, Media $media): JsonResponse
    {
        $this->assertAdmin($request);
        $data = $request->validate(['reason' => ['required', 'string', 'min:3']]);
        $media = $this->takedown->takedownMedia($request->user(), $media, $data['reason']);

        return response()->json(['message' => 'Media removed from public API, search and playback.', 'publication_status' => $media->publication_status->value]);
    }

    public function reactivateUser(Request $request, User $user): JsonResponse
    {
        $this->assertAdmin($request);
        $user->is_active = true; // not mass-assignable; set explicitly
        $user->save();
        $this->audit->log($request->user(), 'user.reactivated', User::class, $user->getKey());

        return response()->json(['message' => 'Account reactivated.']);
    }

    // --- processing health + retry controls ---
    public function processingHealth(Request $request): JsonResponse
    {
        $this->assertAdmin($request);

        $byState = MediaProcessingStage::query()
            ->selectRaw('state, count(*) as total')
            ->groupBy('state')
            ->pluck('total', 'state');
        $byStage = MediaProcessingStage::query()
            ->selectRaw('stage, count(*) as total')
            ->groupBy('stage')
            ->pluck('total', 'stage');

        return response()->json(['data' => ['by_state' => $byState, 'by_stage' => $byStage]]);
    }

    public function failedProcessing(Request $request)
    {
        $this->assertAdmin($request);

        return MediaProcessingStage::query()
            ->whereIn('state', ['retryable_failed', 'permanent_failed'])
            ->latest()->paginate(20);
    }

    public function retryProcessing(Request $request, MediaProcessingStage $stage): JsonResponse
    {
        $this->assertAdmin($request);
        $stage->update([
            'state' => 'queued',
            'error_category' => null,
            'error_detail' => null,
        ]);
        // Real dispatch to the worker queue is wired in Phase 5; this clears the
        // failure so it can be retried. Never exposes private object keys/URLs.
        $this->audit->log($request->user(), 'processing.retry', MediaProcessingStage::class, $stage->getKey(), after: ['stage' => $stage->stage->value]);

        return response()->json(['message' => 'Stage requeued.']);
    }

    private function assertAdmin(Request $request): void
    {
        if (! $request->user()->hasPermissionTo('review.submissions') && ! $request->user()->hasPermissionTo('manage.system')) {
            abort(403);
        }
    }
}
