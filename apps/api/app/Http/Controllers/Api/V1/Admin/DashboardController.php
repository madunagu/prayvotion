<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\ContentReport;
use App\Models\Media;
use App\Models\MediaProcessingStage;
use App\Models\MediaSubmission;
use App\Models\PlaybackSession;
use App\Models\SearchIndexOutbox;
use App\Models\UploadAuditLog;
use App\Models\UploadSession;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user->hasPermissionTo('review.submissions') && ! $user->hasPermissionTo('manage.system')) {
            abort(403);
        }

        $processingByState = MediaProcessingStage::query()
            ->selectRaw('state, count(*) as total')
            ->groupBy('state')
            ->pluck('total', 'state');

        $uploadsByState = UploadSession::query()
            ->selectRaw('state, count(*) as total')
            ->groupBy('state')
            ->pluck('total', 'state');

        $recentAudit = DB::table('admin_audit_logs')
            ->select(['id', 'action', 'target_type', 'target_id', 'actor_id', 'created_at'])
            ->latest('created_at')
            ->limit(12)
            ->get();

        $recentFailed = MediaProcessingStage::query()
            ->whereIn('state', ['retryable_failed', 'permanent_failed'])
            ->latest('updated_at')
            ->limit(8)
            ->get(['id', 'stage', 'state', 'error_category', 'updated_at', 'media_asset_id']);

        $recentUploads = UploadAuditLog::query()
            ->latest('created_at')
            ->limit(10)
            ->get(['id', 'action', 'upload_session_id', 'actor_id', 'created_at']);

        return response()->json(['data' => [
            'kpis' => [
                'users_total' => User::query()->count(),
                'users_active_24h' => User::query()->where('last_active_at', '>=', now()->subDay())->count(),
                'media_total' => Media::query()->count(),
                'media_published' => Media::query()->where('publication_status', 'published')->count(),
                'submissions_pending' => MediaSubmission::query()->where('editorial_status', 'pending_approval')->count(),
                'reports_open' => ContentReport::query()->where('status', 'open')->count(),
                'playback_sessions_24h' => PlaybackSession::query()->where('created_at', '>=', now()->subDay())->count(),
                'search_outbox_pending' => SearchIndexOutbox::query()->where('status', 'pending')->count(),
            ],
            'processing_by_state' => $processingByState,
            'uploads_by_state' => $uploadsByState,
            'recent_audit' => $recentAudit,
            'recent_failed_processing' => $recentFailed,
            'recent_upload_events' => $recentUploads,
        ]]);
    }
}
