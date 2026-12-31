'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

type Submission = Record<string, unknown>;

export default function AdminPage() {
  const [items, setItems] = useState<Submission[]>([]);
  const [status, setStatus] = useState<'loading' | 'ready' | 'error' | 'forbidden'>('loading');
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const res = await api.adminReviews();
        if (cancelled) return;
        setItems(res.data ?? []);
        setStatus('ready');
      } catch (e: unknown) {
        if (cancelled) return;
        if (e instanceof ApiError && (e.status === 401 || e.status === 403)) {
          setStatus('forbidden');
          setError(e.status === 401 ? 'Please sign in as an admin to access this panel.' : 'You do not have permission to access the admin panel.');
        } else {
          setStatus('error');
          setError(e instanceof Error ? e.message : 'Could not load admin queue.');
        }
      }
    })();
    return () => { cancelled = true; };
  }, []);

  return (
    <AdminShell title="Reviews" subtitle="Review and approve submitted content before publication">
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading review queue…</span></div>}
      {status === 'forbidden' && <div className="admin-card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><p className="admin-muted" style={{ marginTop: 10 }}><Link href="/admin/login">Go to admin login</Link></p></div>}
      {status === 'error' && <div className="state error">{error}</div>}
      {status === 'ready' && (
        <div className="admin-card" style={{ padding: 0 }}>
          {items.length === 0 && <div className="state">No submissions pending review.</div>}
          {items.map((s) => {
            const id = String(s.id ?? '');
            const title = String((s.title as string) ?? (s.name as string) ?? (s.media as Record<string, unknown> | undefined)?.title ?? `Submission ${id}`);
            const editorial = String(s.editorial_status ?? s.status ?? 'pending');
            const type = String(s.media_type ?? (s.media as Record<string, unknown> | undefined)?.media_type ?? 'media');
            const submitted = String(s.submitted_at ?? s.created_at ?? '');
            return (
              <div className="row" key={id}>
                <div className="row-main">
                  <Link href={`/admin/reviews/${id}`} className="row-title">{title}</Link>
                  <div className="row-sub">{type} · {editorial}{submitted ? ` · ${new Date(submitted).toLocaleString()}` : ''}</div>
                </div>
                <Link className="btn ghost" href={`/admin/reviews/${id}`}>Review</Link>
              </div>
            );
          })}
        </div>
      )}
    </AdminShell>
  );
}
