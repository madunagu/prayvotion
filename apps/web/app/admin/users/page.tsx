'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

export default function AdminUsersPage() {
  const [items, setItems] = useState<Array<Record<string, unknown>>>([]);
  const [status, setStatus] = useState<'loading' | 'ready' | 'error' | 'forbidden'>('loading');
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const res = await api.adminUsers();
        if (!cancelled) { setItems(res); setStatus('ready'); }
      } catch (e: unknown) {
        if (cancelled) return;
        if (e instanceof ApiError && (e.status === 401 || e.status === 403)) { setStatus('forbidden'); setError(e.message); }
        else { setStatus('error'); setError(e instanceof Error ? e.message : 'Could not load users.'); }
      }
    })();
    return () => { cancelled = true; };
  }, []);

  return (
    <AdminShell title="Users" subtitle="Registered accounts and roles">
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading users…</span></div>}
      {status === 'forbidden' && <div className="admin-card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><p className="admin-muted" style={{ marginTop: 10 }}><Link href="/admin/login">Go to admin login</Link></p></div>}
      {status === 'error' && <div className="state error">{error}</div>}
      {status === 'ready' && (
        <div className="admin-card" style={{ padding: 0 }}>
          {items.length === 0 && <div className="state">No users found.</div>}
          {items.map((u, i) => (
            <div className="row" key={String(u.id ?? i)}>
              <div className="row-main">
                <div className="row-title">{String(u.name ?? u.email ?? u.id ?? 'User')}</div>
                <div className="row-sub">{String(u.email ?? '')}</div>
                <div className="row-sub">{Array.isArray(u.roles) ? (u.roles as string[]).join(', ') : ''}</div>
              </div>
              <span className={u.is_active === false ? 'chip' : 'chip active'}>{u.is_active === false ? 'inactive' : 'active'}</span>
            </div>
          ))}
        </div>
      )}
    </AdminShell>
  );
}
