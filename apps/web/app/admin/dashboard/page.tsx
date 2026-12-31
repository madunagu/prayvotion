'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

type Dash = Record<string, unknown>;

function n(v: unknown): string {
  const num = typeof v === 'number' ? v : Number(v ?? 0);
  return Number.isFinite(num) ? num.toLocaleString() : '0';
}

export default function AdminDashboardPage() {
  const [data, setData] = useState<Dash | null>(null);
  const [reports, setReports] = useState<Array<Record<string, unknown>>>([]);
  const [error, setError] = useState('');
  const [status, setStatus] = useState<'loading' | 'ready' | 'error'>('loading');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      setError('');
      try {
        const [d, r] = await Promise.all([api.adminDashboard(), api.adminReports().catch(() => [] as Array<Record<string, unknown>>)]);
        if (cancelled) return;
        setData(d);
        setReports(r);
        setStatus('ready');
      } catch (e: unknown) {
        if (cancelled) return;
        setStatus('error');
        setError(e instanceof ApiError ? e.message : 'Could not load dashboard.');
      }
    })();
    return () => { cancelled = true; };
  }, []);

  const kpis = (data?.kpis ?? {}) as Record<string, unknown>;
  const processing = (data?.processing_by_state ?? {}) as Record<string, unknown>;
  const uploads = (data?.uploads_by_state ?? {}) as Record<string, unknown>;
  const audit = (data?.recent_audit ?? []) as Array<Record<string, unknown>>;
  const failed = (data?.recent_failed_processing ?? []) as Array<Record<string, unknown>>;
  const uploadEvents = (data?.recent_upload_events ?? []) as Array<Record<string, unknown>>;

  const failedCount = Number(processing.retryable_failed ?? 0) + Number(processing.permanent_failed ?? 0);
  const pendingOutbox = Number(kpis.search_outbox_pending ?? 0);

  return (
    <AdminShell title="Activity" subtitle="Monitor web & mobile app activity, traffic signals, and errors">
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading dashboard…</span></div>}
      {status === 'error' && <div className="admin-card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><button className="admin-primary-btn" style={{ marginTop: 12 }} onClick={() => window.location.reload()}>Retry</button></div>}

      {status === 'ready' && (
        <div className="admin-stack">
          <section className="admin-kpi-grid">
            <Kpi label="Total users" value={n(kpis.users_total)} note={`${n(kpis.users_active_24h)} active/updated in 24h`} />
            <Kpi label="Published media" value={n(kpis.media_published)} note={`${n(kpis.media_total)} total media`} accent />
            <Kpi label="Playback activity (24h)" value={n(kpis.playback_sessions_24h)} note="Playback history events (web + mobile)" />
            <Kpi label="Pending reviews" value={n(kpis.submissions_pending)} note="Needs admin decision" />
            <Kpi label="Open reports" value={n(kpis.reports_open)} note="Moderation queue" warn={Number(kpis.reports_open ?? 0) > 0} />
            <Kpi label="Processing failures" value={n(failedCount)} note={`${n(pendingOutbox)} search outbox pending`} warn={failedCount > 0 || pendingOutbox > 0} />
          </section>

          <section className="admin-grid-2">
            <div className="admin-card">
              <div className="admin-card-head">
                <div>
                  <h2 className="admin-card-title">Processing health</h2>
                  <p className="admin-card-sub">Background job states (errors/failures surface here)</p>
                </div>
              </div>
              <div className="admin-bars">
                {Object.keys(processing).length === 0 && <p className="admin-muted">No processing stage data yet.</p>}
                {Object.entries(processing).map(([key, val]) => (
                  <BarRow key={key} label={key} value={Number(val ?? 0)} max={Math.max(1, ...Object.values(processing).map((x) => Number(x ?? 0)))} tone={key.includes('failed') ? 'danger' : 'ok'} />
                ))}
              </div>
            </div>

            <div className="admin-card">
              <div className="admin-card-head">
                <div>
                  <h2 className="admin-card-title">Uploads</h2>
                  <p className="admin-card-sub">Upload session states (web/mobile uploads)</p>
                </div>
              </div>
              <div className="admin-bars">
                {Object.keys(uploads).length === 0 && <p className="admin-muted">No upload data yet.</p>}
                {Object.entries(uploads).map(([key, val]) => (
                  <BarRow key={key} label={key} value={Number(val ?? 0)} max={Math.max(1, ...Object.values(uploads).map((x) => Number(x ?? 0)))} tone="ok" />
                ))}
              </div>
            </div>
          </section>

          <section className="admin-grid-2">
            <div className="admin-card">
              <div className="admin-card-head">
                <div>
                  <h2 className="admin-card-title">Recent activity</h2>
                  <p className="admin-card-sub">Latest audit events across admin actions</p>
                </div>
                <Link className="admin-link" href="/admin/audit">View all</Link>
              </div>
              <div className="admin-table-wrap">
                <table className="admin-table">
                  <thead><tr><th>Action</th><th>Target</th><th>Time</th></tr></thead>
                  <tbody>
                    {audit.length === 0 && <tr><td colSpan={3} className="admin-muted">No recent audit events.</td></tr>}
                    {audit.map((row, i) => (
                      <tr key={String(row.id ?? i)}>
                        <td><span className="admin-pill-sm">{String(row.action ?? '')}</span></td>
                        <td className="admin-muted">{String(row.target_type ?? '')}{row.target_id ? ` · ${String(row.target_id).slice(0, 8)}` : ''}</td>
                        <td className="admin-muted">{row.created_at ? new Date(String(row.created_at)).toLocaleString() : ''}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>

            <div className="admin-card">
              <div className="admin-card-head">
                <div>
                  <h2 className="admin-card-title">Errors & failed processing</h2>
                  <p className="admin-card-sub">Items needing attention</p>
                </div>
              </div>
              <div className="admin-list">
                {failed.length === 0 && <p className="admin-muted">No failed processing stages.</p>}
                {failed.map((row, i) => (
                  <div className="admin-list-item" key={String(row.id ?? i)}>
                    <div>
                      <div className="admin-list-title">{String(row.stage ?? 'stage')} <span className="admin-danger">{String(row.state ?? '')}</span></div>
                      <div className="admin-muted">{String(row.error_category ?? 'No error category')}</div>
                    </div>
                    <div className="admin-muted">{row.updated_at ? new Date(String(row.updated_at)).toLocaleString() : ''}</div>
                  </div>
                ))}
              </div>
              <div style={{ marginTop: 14, display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                <Link className="admin-secondary-btn" href="/admin">Review queue</Link>
                <Link className="admin-secondary-btn" href="/admin/reports">Moderation</Link>
              </div>
            </div>
          </section>

          <section className="admin-grid-2">
            <div className="admin-card">
              <div className="admin-card-head">
                <div>
                  <h2 className="admin-card-title">Recent upload events</h2>
                  <p className="admin-card-sub">Upload activity from web/mobile clients</p>
                </div>
              </div>
              <div className="admin-table-wrap">
                <table className="admin-table">
                  <thead><tr><th>Action</th><th>Session</th><th>Time</th></tr></thead>
                  <tbody>
                    {uploadEvents.length === 0 && <tr><td colSpan={3} className="admin-muted">No upload events yet.</td></tr>}
                    {uploadEvents.map((row, i) => (
                      <tr key={String(row.id ?? i)}>
                        <td>{String(row.action ?? '')}</td>
                        <td className="admin-muted">{String(row.upload_id ?? row.upload_session_id ?? '').slice(0, 10)}</td>
                        <td className="admin-muted">{row.created_at ? new Date(String(row.created_at)).toLocaleString() : ''}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>

            <div className="admin-card">
              <div className="admin-card-head">
                <div>
                  <h2 className="admin-card-title">Moderation queue</h2>
                  <p className="admin-card-sub">Open content reports</p>
                </div>
                <Link className="admin-link" href="/admin/reports">Open</Link>
              </div>
              <div className="admin-list">
                {reports.length === 0 && <p className="admin-muted">No open reports.</p>}
                {reports.slice(0, 6).map((r, i) => (
                  <div className="admin-list-item" key={String(r.id ?? i)}>
                    <div>
                      <div className="admin-list-title">{String(r.reason ?? 'Report')}</div>
                      <div className="admin-muted">{String(r.target_type ?? '')} · {String(r.target_id ?? '').slice(0, 8)}</div>
                    </div>
                    <span className="admin-pill-sm">{String(r.status ?? 'open')}</span>
                  </div>
                ))}
              </div>
            </div>
          </section>
        </div>
      )}
    </AdminShell>
  );
}

function Kpi({ label, value, note, accent, warn }: { label: string; value: string; note: string; accent?: boolean; warn?: boolean }) {
  return (
    <div className={accent ? 'admin-kpi accent' : 'admin-kpi'}>
      <div className="admin-kpi-label">{label}</div>
      <div className="admin-kpi-value">{value}</div>
      <div className={warn ? 'admin-kpi-note warn' : 'admin-kpi-note'}>{note}</div>
    </div>
  );
}

function BarRow({ label, value, max, tone }: { label: string; value: number; max: number; tone: 'ok' | 'danger' }) {
  const pct = Math.max(6, Math.round((value / max) * 100));
  return (
    <div className="admin-bar-row">
      <div className="admin-bar-meta"><span>{label}</span><span>{value}</span></div>
      <div className="admin-bar-track"><div className={tone === 'danger' ? 'admin-bar-fill danger' : 'admin-bar-fill'} style={{ width: `${pct}%` }} /></div>
    </div>
  );
}
