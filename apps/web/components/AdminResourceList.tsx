'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

type Kind = 'posts'|'devotionals'|'tracks'|'events'|'playlists'|'artists'|'categories'|'comments'|'organisations';

function titleOf(_kind: Kind, row: Record<string, unknown>): string {
  return String(row.title ?? row.name ?? row.body ?? row.id ?? 'Item');
}
function metaOf(_kind: Kind, row: Record<string, unknown>): string {
  const parts: string[] = [];
  if (row.status) parts.push(String(row.status));
  if (row.publication_status) parts.push(String(row.publication_status));
  if (row.media_type) parts.push(String(row.media_type));
  if (row.visibility) parts.push(String(row.visibility));
  if (row.slug) parts.push(String(row.slug));
  if (row.starts_at) parts.push(`starts ${String(row.starts_at)}`);
  if (row.created_at) parts.push(String(row.created_at));
  return parts.join(' · ');
}

export function AdminResourceList({ kind, title, subtitle }: { kind: Kind; title: string; subtitle?: string }) {
  const [items, setItems] = useState<Array<Record<string, unknown>>>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'|'forbidden'>('loading');
  const [error, setError] = useState('');
  const [page, setPage] = useState(1);
  const [lastPage, setLastPage] = useState(1);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      try {
        const res = await api.adminContentPaged(kind, page, 20);
        if (cancelled) return;
        setItems(res.items);
        const meta = (res.meta ?? {}) as Record<string, unknown>;
        setLastPage(Number(meta.last_page ?? 1) || 1);
        setStatus('ready');
      } catch (e: unknown) {
        if (cancelled) return;
        if (e instanceof ApiError && (e.status === 401 || e.status === 403)) { setStatus('forbidden'); setError(e.message); }
        else { setStatus('error'); setError(e instanceof Error ? e.message : 'Could not load.'); }
      }
    })();
    return () => { cancelled = true; };
  }, [kind, page]);

  return (
    <AdminShell title={title} subtitle={subtitle}>
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading…</span></div>}
      {status === 'forbidden' && <div className="admin-card"><div className="state error" style={{ minHeight: 0 }}>{error}</div></div>}
      {status === 'error' && <div className="state error">{error}</div>}
      {status === 'ready' && (
        <div className="admin-card" style={{ padding: 0 }}>
          {items.length === 0 && <div className="state">No {kind} found.</div>}
          {items.map((row, i) => (
            <div className="row" key={String(row.id ?? i)}>
              <div className="row-main">
                <div className="row-title">{titleOf(kind, row)}</div>
                <div className="row-sub">{metaOf(kind, row)}</div>
              </div>
            </div>
          ))}
          <div style={{ display:'flex', gap:8, padding:14, alignItems:'center' }}>
            <button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button>
            <span className="row-sub">Page {page} / {lastPage}</span>
            <button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button>
          </div>
        </div>
      )}
    </AdminShell>
  );
}
