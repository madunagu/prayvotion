<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\MediaProcessingStage;
use App\Models\SearchIndexOutbox;
use App\Models\UploadAuditLog;
use App\Models\UploadSession;
use Illuminate\Http\Response;

/**
 * Minimal Prometheus text exposition for development/self-hosted monitoring.
 * Protected by a server-side token; never exposes secrets, private URLs or PII.
 */
class MetricsController extends Controller
{
    public function __invoke(): Response
    {
        $token = (string) config('monitoring.token', '');
        $provided = request()->header('X-Metrics-Token', '')
            ?: (string) preg_replace('/^Bearer\s+/i', '', (string) request()->header('Authorization', ''));

        if ($token === '' || ! hash_equals($token, $provided)) {
            abort(404);
        }

        $lines = [
            '# HELP prayvotion_up Whether the API is responding.',
            '# TYPE prayvotion_up gauge',
            'prayvotion_up 1',
            '# HELP search_outbox_pending_total Pending search index events.',
            '# TYPE search_outbox_pending_total gauge',
            'search_outbox_pending_total '.SearchIndexOutbox::query()->where('status', 'pending')->count(),
            '# HELP processing_stage_total Processing stages by state.',
            '# TYPE processing_stage_total gauge',
        ];

        foreach (MediaProcessingStage::query()->selectRaw('state, count(*) as total')->groupBy('state')->pluck('total', 'state') as $state => $total) {
            $lines[] = sprintf('processing_stage_total{state="%s"} %d', $this->label((string) $state), (int) $total);
        }

        $lines[] = '# HELP upload_sessions_total Upload sessions by state.';
        $lines[] = '# TYPE upload_sessions_total gauge';
        foreach (UploadSession::query()->selectRaw('state, count(*) as total')->groupBy('state')->pluck('total', 'state') as $state => $total) {
            $lines[] = sprintf('upload_sessions_total{state="%s"} %d', $this->label((string) $state), (int) $total);
        }

        $lines[] = '# HELP upload_events_total Upload audit events by action.';
        $lines[] = '# TYPE upload_events_total counter';
        foreach (UploadAuditLog::query()->selectRaw('action, count(*) as total')->groupBy('action')->pluck('total', 'action') as $action => $total) {
            $lines[] = sprintf('upload_events_total{action="%s"} %d', $this->label((string) $action), (int) $total);
        }

        // Best-effort storage gauges; 0 when storage is not yet configured.
        $privateDisk = config('filesystems.disks.s3.bucket') ? 's3' : 'local';
        $lines[] = '# HELP storage_available_bytes Available bytes on the configured disk (best effort).';
        $lines[] = '# TYPE storage_available_bytes gauge';
        $free = @disk_free_space(storage_path());
        $lines[] = 'storage_available_bytes '.($free === false ? 0 : (int) $free);
        $lines[] = '# HELP storage_total_bytes Total bytes on the configured disk (best effort).';
        $lines[] = '# TYPE storage_total_bytes gauge';
        $total = @disk_total_space(storage_path());
        $lines[] = 'storage_total_bytes '.($total === false ? 0 : (int) $total);
        $lines[] = '# HELP prayvotion_disk_info Configured storage disk.';
        $lines[] = '# TYPE prayvotion_disk_info gauge';
        $lines[] = sprintf('prayvotion_disk_info{disk="%s"} 1', $this->label($privateDisk));

        return response(
            implode("\n", $lines)."\n",
            200,
            ['Content-Type' => 'text/plain; version=0.0.4; charset=utf-8'],
        );
    }

    private function label(string $value): string
    {
        return str_replace(['\\', '"', "\n"], ['\\\\', '\\"', ''], $value);
    }
}
