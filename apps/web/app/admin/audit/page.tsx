'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { PageTopBar } from '@/components/PageTopBar';
import { api, ApiError } from '@/lib/api';

export default function AdminAuditPage() {
  const [items, setItems] = useState<Array<Record<string, unknown>>>([]);
  const [status, setStatus] = useState<'loading' | 'ready' | 'error' | 'forbidden'>('loading');
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const res = await api.adminAuditLogs();
        if (cancelled) return;
        setItems(res);
        setStatus('ready');
      } catch (e: unknown) {
        if (cancelled) return;
        if (e instanceof ApiError && (e.status === 401 || e.status === 403)) {
          setStatus('forbidden');
          setError(e.status === 401 ? 'Please sign in as an admin.' : 'You do not have permission to view audit logs.');
        } else {
          setStatus('error');
          setError(e instanceof Error ? e.message : 'Could not load audit logs.');
        }
      }
    })();
    return () => { cancelled = true; };
  }, []);

  return (
    <section className="page-with-topbar">
      <PageTopBar title="Audit logs" subtitle="Privileged actions recorded by the API." backHref="/admin" />
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading audit logs…</span></div>}
      {status === 'forbidden' && <div className="card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><p className="row-sub" style={{ marginTop: 10 }}><Link href="/login">Go to login</Link></p></div>}
      {status === 'error' && <div className="state error">{error}</div>}
      {status === 'ready' && (
        <div className="card" style={{ padding: 0 }}>
          {items.length === 0 && <div className="state">No audit log entries.</div>}
          {items.map((log, i) => (
            <div className="row" key={String(log.id ?? i)}>
              <div className="row-main">
                <div className="row-title">{String(log.action ?? log.event ?? 'Audit event')}</div>
                <div className="row-sub">{String(log.description ?? log.target_type ?? '')} {log.target_id ? `· ${String(log.target_id)}` : ''}</div>
                <div className="row-sub">{String(log.created_at ?? '')}</div>
              </div>
            </div>
          ))}
        </div>
      )}
    </section>
  );
}
