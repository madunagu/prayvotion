'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

export default function AdminReportsPage() {
  const [items, setItems] = useState<Array<Record<string, unknown>>>([]);
  const [status, setStatus] = useState<'loading' | 'ready' | 'error' | 'forbidden'>('loading');
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const res = await api.adminReports();
        if (!cancelled) { setItems(res); setStatus('ready'); }
      } catch (e: unknown) {
        if (cancelled) return;
        if (e instanceof ApiError && (e.status === 401 || e.status === 403)) { setStatus('forbidden'); setError(e.message); }
        else { setStatus('error'); setError(e instanceof Error ? e.message : 'Could not load reports.'); }
      }
    })();
    return () => { cancelled = true; };
  }, []);

  return (
    <AdminShell title="Moderation" subtitle="Open content reports and moderation queue">
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading reports…</span></div>}
      {status === 'forbidden' && <div className="admin-card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><p className="admin-muted" style={{ marginTop: 10 }}><Link href="/admin/login">Go to admin login</Link></p></div>}
      {status === 'error' && <div className="state error">{error}</div>}
      {status === 'ready' && (
        <div className="admin-card" style={{ padding: 0 }}>
          {items.length === 0 && <div className="state">No open reports.</div>}
          {items.map((r, i) => (
            <div className="row" key={String(r.id ?? i)}>
              <div className="row-main">
                <div className="row-title">{String(r.reason ?? 'Report')}</div>
                <div className="row-sub">{String(r.target_type ?? '')} · {String(r.target_id ?? '')}</div>
                {r.detail ? <div className="row-sub">{String(r.detail)}</div> : null}
              </div>
              <span className="chip active">{String(r.status ?? 'open')}</span>
            </div>
          ))}
        </div>
      )}
    </AdminShell>
  );
}
