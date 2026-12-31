<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\ContentReport;
use App\Models\ContentView;
use App\Models\Media;
use App\Models\MediaProcessingStage;
use App\Models\MediaSubmission;
use App\Models\PlaybackHistory;
use App\Models\SearchIndexOutbox;
use App\Models\UploadAuditLog;
use App\Models\UploadSession;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

class DashboardController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user->hasPermissionTo('review.submissions') && ! $user->hasPermissionTo('manage.system')) {
            abort(403);
        }

        $range = (string) $request->query('range', 'week');
        if (! in_array($range, ['day', 'week', 'month', 'year'], true)) {
            $range = 'week';
        }
        [$from, $bucketFormat, $labels] = $this->rangeConfig($range);

        $processingByState = MediaProcessingStage::query()
            ->selectRaw('state, count(*) as total')
            ->groupBy('state')
            ->pluck('total', 'state');

        $uploadsByState = UploadSession::query()
            ->selectRaw('state, count(*) as total')
            ->groupBy('state')
            ->pluck('total', 'state');

        $recentAudit = Schema::hasTable('admin_audit_logs')
            ? DB::table('admin_audit_logs')
                ->select(['id', 'action', 'target_type', 'target_id', 'actor_id', 'created_at'])
                ->latest('created_at')
                ->limit(12)
                ->get()
            : collect();

        $recentFailed = MediaProcessingStage::query()
            ->whereIn('state', ['retryable_failed', 'permanent_failed'])
            ->latest('updated_at')
            ->limit(8)
            ->get(['id', 'stage', 'state', 'error_category', 'updated_at', 'media_id']);

        $recentUploads = UploadAuditLog::query()
            ->latest('created_at')
            ->limit(10)
            ->get(['id', 'action', 'upload_id', 'actor_id', 'created_at']);

        $usersActive24h = Schema::hasColumn('users', 'last_active_at')
            ? User::query()->where('last_active_at', '>=', now()->subDay())->count()
            : User::query()->where('updated_at', '>=', now()->subDay())->count();

        $playback24h = Schema::hasTable('playback_history')
            ? PlaybackHistory::query()->where('played_at', '>=', now()->subDay())->count()
            : 0;

        $pendingSubmissions = Schema::hasColumn('media_submissions', 'editorial_status')
            ? MediaSubmission::query()->where('editorial_status', 'pending_approval')->count()
            : 0;

        $series = [
            'users' => $this->series(User::query(), 'created_at', $from, $range),
            'active_users' => Schema::hasTable('playback_history')
                ? $this->distinctSeries('playback_history', 'user_id', 'played_at', $from, $range)
                : $this->series(User::query(), 'updated_at', $from, $range),
            'views' => Schema::hasTable('content_views')
                ? $this->series(ContentView::query(), 'created_at', $from, $range)
                : [],
            'streams' => Schema::hasTable('playback_history')
                ? $this->series(PlaybackHistory::query(), 'played_at', $from, $range)
                : [],
        ];

        return response()->json(['data' => [
            'range' => $range,
            'kpis' => [
                'users_total' => User::query()->count(),
                'users_active_24h' => $usersActive24h,
                'media_total' => Media::query()->count(),
                'media_published' => Media::query()->where('publication_status', 'published')->count(),
                'submissions_pending' => $pendingSubmissions,
                'reports_open' => ContentReport::query()->where('status', 'open')->count(),
                'playback_sessions_24h' => $playback24h,
                'views_24h' => Schema::hasTable('content_views') ? ContentView::query()->where('created_at', '>=', now()->subDay())->count() : 0,
                'search_outbox_pending' => SearchIndexOutbox::query()->where('status', 'pending')->count(),
            ],
            'series' => $series,
            'processing_by_state' => $processingByState,
            'uploads_by_state' => $uploadsByState,
            'recent_audit' => $recentAudit,
            'recent_failed_processing' => $recentFailed,
            'recent_upload_events' => $recentUploads,
        ]]);
    }

    /**
     * @return array{0: Carbon, 1: string, 2: array<int,string>}
     */
    private function rangeConfig(string $range): array
    {
        return match ($range) {
            'day' => [now()->startOfDay(), '%Y-%m-%d %H:00:00', []],
            'week' => [now()->subDays(6)->startOfDay(), '%Y-%m-%d', []],
            'month' => [now()->subDays(29)->startOfDay(), '%Y-%m-%d', []],
            'year' => [now()->startOfYear(), '%Y-%m', []],
            default => [now()->subDays(6)->startOfDay(), '%Y-%m-%d', []],
        };
    }

    /**
     * @param  Builder<Model>  $query
     * @return array<int, array{label:string,value:int}>
     */
    private function series($query, string $column, Carbon $from, string $range): array
    {
        $expr = $this->bucketExpr($column, $range);
        $rows = $query
            ->where($column, '>=', $from)
            ->selectRaw("$expr as bucket, count(*) as total")
            ->groupBy('bucket')
            ->orderBy('bucket')
            ->pluck('total', 'bucket');

        return $this->fillBuckets($rows->all(), $from, $range);
    }

    /**
     * @return array<int, array{label:string,value:int}>
     */
    private function distinctSeries(string $table, string $distinctColumn, string $dateColumn, Carbon $from, string $range): array
    {
        $expr = $this->bucketExpr($dateColumn, $range);
        $rows = DB::table($table)
            ->where($dateColumn, '>=', $from)
            ->selectRaw("$expr as bucket, count(distinct $distinctColumn) as total")
            ->groupBy('bucket')
            ->orderBy('bucket')
            ->pluck('total', 'bucket');

        return $this->fillBuckets($rows->all(), $from, $range);
    }

    private function bucketExpr(string $column, string $range): string
    {
        $driver = DB::connection()->getDriverName();
        if ($driver === 'sqlite') {
            return match ($range) {
                'day' => "strftime('%Y-%m-%d %H:00', $column)",
                'year' => "strftime('%Y-%m', $column)",
                default => "strftime('%Y-%m-%d', $column)",
            };
        }

        $format = match ($range) {
            'day' => 'YYYY-MM-DD HH24:00',
            'year' => 'YYYY-MM',
            default => 'YYYY-MM-DD',
        };

        return "to_char($column, '$format')";
    }

    /**
     * @param  array<string, int|string>  $rows
     * @return array<int, array{label:string,value:int}>
     */
    private function fillBuckets(array $rows, Carbon $from, string $range): array
    {
        $out = [];
        if ($range === 'day') {
            $cursor = $from->copy();
            $end = now()->endOfHour();
            while ($cursor <= $end) {
                $key = $cursor->format('Y-m-d H:00');
                $out[] = ['label' => $cursor->format('H:00'), 'value' => (int) ($rows[$key] ?? 0)];
                $cursor->addHour();
            }

            return $out;
        }
        if ($range === 'year') {
            $cursor = $from->copy()->startOfMonth();
            $end = now()->startOfMonth();
            while ($cursor <= $end) {
                $key = $cursor->format('Y-m');
                $out[] = ['label' => $cursor->format('M'), 'value' => (int) ($rows[$key] ?? 0)];
                $cursor->addMonth();
            }

            return $out;
        }

        $days = $range === 'month' ? 29 : 6;
        $cursor = $from->copy()->startOfDay();
        for ($i = 0; $i <= $days; $i++) {
            $key = $cursor->format('Y-m-d');
            $out[] = ['label' => $range === 'month' ? $cursor->format('M j') : $cursor->format('D'), 'value' => (int) ($rows[$key] ?? 0)];
            $cursor->addDay();
        }

        return $out;
    }
}
