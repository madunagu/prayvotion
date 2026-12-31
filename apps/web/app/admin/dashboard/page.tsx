'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

type Dash = Record<string, unknown>;
type Point = { label: string; value: number };
const RANGES = ['day', 'week', 'month', 'year'] as const;
type Range = typeof RANGES[number];

function n(v: unknown): string {
  const num = typeof v === 'number' ? v : Number(v ?? 0);
  return Number.isFinite(num) ? num.toLocaleString() : '0';
}

export default function AdminDashboardPage() {
  const [data, setData] = useState<Dash | null>(null);
  const [reports, setReports] = useState<Array<Record<string, unknown>>>([]);
  const [error, setError] = useState('');
  const [status, setStatus] = useState<'loading' | 'ready' | 'error'>('loading');
  const [range, setRange] = useState<Range>('week');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      setError('');
      try {
        const [d, r] = await Promise.all([api.adminDashboard(range), api.adminReports().catch(() => [] as Array<Record<string, unknown>>)]);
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
  }, [range]);

  const kpis = (data?.kpis ?? {}) as Record<string, unknown>;
  const processing = (data?.processing_by_state ?? {}) as Record<string, unknown>;
  const uploads = (data?.uploads_by_state ?? {}) as Record<string, unknown>;
  const audit = (data?.recent_audit ?? []) as Array<Record<string, unknown>>;
  const failed = (data?.recent_failed_processing ?? []) as Array<Record<string, unknown>>;
  const uploadEvents = (data?.recent_upload_events ?? []) as Array<Record<string, unknown>>;
  const series = (data?.series ?? {}) as Record<string, Point[]>;

  const failedCount = Number(processing.retryable_failed ?? 0) + Number(processing.permanent_failed ?? 0);
  const pendingOutbox = Number(kpis.search_outbox_pending ?? 0);

  return (
    <AdminShell title="Activity" subtitle="Monitor web & mobile app activity, traffic signals, and errors">
      <div className="admin-toolbar">
        <div className="admin-segmented" role="tablist" aria-label="Timeframe">
          {RANGES.map((r) => (
            <button key={r} data-range={r} className={range === r ? 'admin-seg active' : 'admin-seg'} onClick={() => setRange(r)}>
              {r.toUpperCase()}
            </button>
          ))}
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button className="admin-pill" onClick={() => setRange((r) => r)} title="Refresh">Refresh</button>
        </div>
      </div>

      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading dashboard…</span></div>}
      {status === 'error' && <div className="admin-card"><div className="state error" style={{ minHeight: 0 }}>{error}</div></div>}

      {status === 'ready' && (
        <div className="admin-stack">
          <section className="admin-kpi-grid">
            <Kpi label="Total users" value={n(kpis.users_total)} note={`${n(kpis.users_active_24h)} active/updated in 24h`} />
            <Kpi label="Published media" value={n(kpis.media_published)} note={`${n(kpis.media_total)} total media`} accent />
            <Kpi label="Playback (24h)" value={n(kpis.playback_sessions_24h)} note="Playback history events" />
            <Kpi label="Views (24h)" value={n(kpis.views_24h)} note="Content views recorded" />
            <Kpi label="Open reports" value={n(kpis.reports_open)} note="Moderation queue" warn={Number(kpis.reports_open ?? 0) > 0} />
            <Kpi label="Processing failures" value={n(failedCount)} note={`${n(pendingOutbox)} search outbox pending`} warn={failedCount > 0 || pendingOutbox > 0} />
          </section>

          <section className="admin-grid-2">
            <ChartCard title="Users" subtitle={`New users · ${range}`} points={series.users ?? []} color="#B47AD0" />
            <ChartCard title="Active users" subtitle={`Active users · ${range}`} points={series.active_users ?? []} color="#8E8399" />
            <ChartCard title="Views" subtitle={`Content views · ${range}`} points={series.views ?? []} color="#D979A1" />
            <ChartCard title="Streams" subtitle={`Playback/streams · ${range}`} points={series.streams ?? []} color="#4FAAB6" />
          </section>

          <section className="admin-grid-2">
            <div className="admin-card">
              <div className="admin-card-head"><div><h2 className="admin-card-title">Processing health</h2><p className="admin-card-sub">Background job states</p></div></div>
              <div className="admin-bars">
                {Object.keys(processing).length === 0 && <p className="admin-muted">No processing stage data yet.</p>}
                {Object.entries(processing).map(([key, val]) => (
                  <BarRow key={key} label={key} value={Number(val ?? 0)} max={Math.max(1, ...Object.values(processing).map((x) => Number(x ?? 0)))} tone={key.includes('failed') ? 'danger' : 'ok'} />
                ))}
              </div>
            </div>
            <div className="admin-card">
              <div className="admin-card-head"><div><h2 className="admin-card-title">Uploads</h2><p className="admin-card-sub">Upload session states</p></div></div>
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
              <div className="admin-card-head"><div><h2 className="admin-card-title">Recent activity</h2><p className="admin-card-sub">Latest audit events</p></div><Link className="admin-link" href="/admin/audit">View all</Link></div>
              <div className="admin-table-wrap">
                <table className="admin-table"><thead><tr><th>Action</th><th>Target</th><th>Time</th></tr></thead><tbody>
                  {audit.length === 0 && <tr><td colSpan={3} className="admin-muted">No recent audit events.</td></tr>}
                  {audit.map((row, i) => (<tr key={String(row.id ?? i)}><td><span className="admin-pill-sm">{String(row.action ?? '')}</span></td><td className="admin-muted">{String(row.target_type ?? '')}{row.target_id ? ` · ${String(row.target_id).slice(0, 8)}` : ''}</td><td className="admin-muted">{row.created_at ? new Date(String(row.created_at)).toLocaleString() : ''}</td></tr>))}
                </tbody></table>
              </div>
            </div>
            <div className="admin-card">
              <div className="admin-card-head"><div><h2 className="admin-card-title">Errors & failed processing</h2><p className="admin-card-sub">Items needing attention</p></div></div>
              <div className="admin-list">
                {failed.length === 0 && <p className="admin-muted">No failed processing stages.</p>}
                {failed.map((row, i) => (<div className="admin-list-item" key={String(row.id ?? i)}><div><div className="admin-list-title">{String(row.stage ?? 'stage')} <span className="admin-danger">{String(row.state ?? '')}</span></div><div className="admin-muted">{String(row.error_category ?? 'No error category')}</div></div><div className="admin-muted">{row.updated_at ? new Date(String(row.updated_at)).toLocaleString() : ''}</div></div>))}
              </div>
              <div style={{ marginTop: 14, display: 'flex', gap: 8, flexWrap: 'wrap' }}><Link className="admin-secondary-btn" href="/admin">Review queue</Link><Link className="admin-secondary-btn" href="/admin/reports">Moderation</Link></div>
            </div>
          </section>
        </div>
      )}
    </AdminShell>
  );
}

function Kpi({ label, value, note, accent, warn }: { label: string; value: string; note: string; accent?: boolean; warn?: boolean }) {
  return (<div className={accent ? 'admin-kpi accent' : 'admin-kpi'}><div className="admin-kpi-label">{label}</div><div className="admin-kpi-value">{value}</div><div className={warn ? 'admin-kpi-note warn' : 'admin-kpi-note'}>{note}</div></div>);
}

function BarRow({ label, value, max, tone }: { label: string; value: number; max: number; tone: 'ok' | 'danger' }) {
  const pct = Math.max(6, Math.round((value / max) * 100));
  return (<div className="admin-bar-row"><div className="admin-bar-meta"><span>{label}</span><span>{value}</span></div><div className="admin-bar-track"><div className={tone === 'danger' ? 'admin-bar-fill danger' : 'admin-bar-fill'} style={{ width: `${pct}%` }} /></div></div>);
}

function ChartCard({ title, subtitle, points, color }: { title: string; subtitle: string; points: Point[]; color: string }) {
  const max = Math.max(1, ...points.map((p) => p.value));
  const w = 560; const h = 180; const pad = 18;
  const coords = points.map((p, i) => {
    const x = pad + (i * ((w - pad * 2) / Math.max(1, points.length - 1)));
    const y = h - pad - ((p.value / max) * (h - pad * 2));
    return { x, y, ...p };
  });
  const line = coords.map((c, i) => `${i === 0 ? 'M' : 'L'} ${c.x.toFixed(1)} ${c.y.toFixed(1)}`).join(' ');
  const area = `${line} L ${(coords[coords.length - 1]?.x ?? w - pad).toFixed(1)} ${(h - pad).toFixed(1)} L ${(coords[0]?.x ?? pad).toFixed(1)} ${(h - pad).toFixed(1)} Z`;
  return (
    <div className="admin-card">
      <div className="admin-card-head"><div><h2 className="admin-card-title">{title}</h2><p className="admin-card-sub">{subtitle}</p></div><div className="admin-pill-sm">{points.reduce((a,p)=>a+p.value,0).toLocaleString()}</div></div>
      <div style={{ width: '100%', overflowX: 'auto' }}>
        <svg viewBox={`0 0 ${w} ${h}`} style={{ width: '100%', minWidth: 320, height: 220, display: 'block' }}>
          {[0,1,2,3].map((i) => { const y = pad + (i * ((h-pad*2)/3)); return <line key={i} x1={pad} x2={w-pad} y1={y} y2={y} stroke="rgba(255,255,255,0.08)" />; })}
          <path d={area} fill={color} fillOpacity="0.12" />
          <path d={line} fill="none" stroke={color} strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />
          {coords.map((c, i) => <circle key={i} cx={c.x} cy={c.y} r="3" fill={color} />)}
        </svg>
      </div>
      <div className="admin-chart-labels">
        {points.filter((_, i) => i === 0 || i === points.length - 1 || i === Math.floor(points.length / 2)).map((p, i) => <span key={i}>{p.label}</span>)}
      </div>
    </div>
  );
}
