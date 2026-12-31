'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { PageTopBar } from '@/components/PageTopBar';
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
    <section className="page-with-topbar">
      <PageTopBar title="Admin panel" subtitle="Review submissions and administrate Prayvotion." backHref="/" />
      <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap', marginBottom: 18 }}>
        <Link className="btn primary" href="/admin">Review queue</Link>
        <Link className="btn ghost" href="/admin/audit">Audit logs</Link>
        <Link className="btn ghost" href="/upload">Upload flow</Link>
      </div>

      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading review queue…</span></div>}
      {status === 'forbidden' && <div className="card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><p className="row-sub" style={{ marginTop: 10 }}>Admin access is enforced by the API (admin/super-admin roles only). <Link href="/login">Go to login</Link></p></div>}
      {status === 'error' && <div className="state error">{error}</div>}

      {status === 'ready' && (
        <div className="card" style={{ padding: 0 }}>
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
    </section>
  );
}
