'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

export default function AdminHealthPage() {
  const [health, setHealth] = useState<Record<string, unknown> | null>(null);
  const [failed, setFailed] = useState<Array<Record<string, unknown>>>([]);
  const [error, setError] = useState('');
  const [status, setStatus] = useState<'loading'|'ready'|'error'>('loading');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const [h, f] = await Promise.all([api.adminProcessingHealth(), api.adminFailedProcessing().catch(() => [])]);
        if (!cancelled) { setHealth(h); setFailed(f); setStatus('ready'); }
      } catch (e: unknown) {
        if (cancelled) return;
        setStatus('error');
        setError(e instanceof ApiError ? e.message : 'Could not load health data.');
      }
    })();
    return () => { cancelled = true; };
  }, []);

  const byState = ((health?.by_state ?? {}) as Record<string, unknown>);
  const byStage = ((health?.by_stage ?? {}) as Record<string, unknown>);

  return (
    <AdminShell title="API / Storage / Transcoding Health" subtitle="Processing health, failures, and operational signals">
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading health…</span></div>}
      {status === 'error' && <div className="state error">{error}</div>}
      {status === 'ready' && (
        <div className="admin-stack">
          <section className="admin-grid-2">
            <div className="admin-card">
              <div className="admin-card-head"><div><h2 className="admin-card-title">Processing by state</h2><p className="admin-card-sub">Background job states</p></div></div>
              <div className="admin-bars">
                {Object.keys(byState).length === 0 && <p className="admin-muted">No data.</p>}
                {Object.entries(byState).map(([k,v]) => <Row key={k} label={k} value={Number(v ?? 0)} danger={k.includes('failed')} />)}
              </div>
            </div>
            <div className="admin-card">
              <div className="admin-card-head"><div><h2 className="admin-card-title">Processing by stage</h2><p className="admin-card-sub">Pipeline stage distribution</p></div></div>
              <div className="admin-bars">
                {Object.keys(byStage).length === 0 && <p className="admin-muted">No data.</p>}
                {Object.entries(byStage).map(([k,v]) => <Row key={k} label={k} value={Number(v ?? 0)} />)}
              </div>
            </div>
          </section>
          <div className="admin-card">
            <div className="admin-card-head"><div><h2 className="admin-card-title">Failed processing</h2><p className="admin-card-sub">Retryable/permanent failures</p></div></div>
            <div className="admin-list">
              {failed.length === 0 && <p className="admin-muted">No failed processing stages.</p>}
              {failed.map((row, i) => {
                const r = row as Record<string, unknown>;
                return (
                <div className="admin-list-item" key={String(r.id ?? i)}>
                  <div>
                    <div className="admin-list-title">{String(r.stage ?? 'stage')} <span className="admin-danger">{String(r.state ?? '')}</span></div>
                    <div className="admin-muted">{String(r.error_category ?? 'No category')} · media {String(r.media_id ?? '').slice(0,8)}</div>
                  </div>
                  <div className="admin-muted">{r.updated_at ? new Date(String(r.updated_at)).toLocaleString() : ''}</div>
                </div>
                );
              })}
            </div>
          </div>
        </div>
      )}
    </AdminShell>
  );
}

function Row({ label, value, danger }: { label: string; value: number; danger?: boolean }) {
  return (
    <div className="admin-bar-row">
      <div className="admin-bar-meta"><span>{label}</span><span>{value}</span></div>
      <div className="admin-bar-track"><div className={danger ? 'admin-bar-fill danger' : 'admin-bar-fill'} style={{ width: `${Math.max(6, Math.min(100, value * 10))}%` }} /></div>
    </div>
  );
}
