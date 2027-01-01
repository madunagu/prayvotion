'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

type UserRow = Record<string, unknown>;
const Icon = ({ p }: { p: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={p}/></svg>);
const editP="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"; const delP="M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";

export default function AdminUsersPage() {
  const [items, setItems] = useState<UserRow[]>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'|'forbidden'>('loading');
  const [error, setError] = useState('');
  const [editing, setEditing] = useState<string | null>(null);
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [busy, setBusy] = useState('');
  const [refresh, setRefresh] = useState(0);
  const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      try {
        const res = await api.adminUsersPaged(page, 20);
        if (!cancelled) { setItems(res.items); setLastPage(Number((res.meta as Record<string,unknown>)?.last_page ?? 1)||1); setStatus('ready'); }
      } catch (e: unknown) {
        if (cancelled) return;
        if (e instanceof ApiError && (e.status === 401 || e.status === 403)) { setStatus('forbidden'); setError(e.message); }
        else { setStatus('error'); setError(e instanceof Error ? e.message : 'Failed to load'); }
      }
    })();
    return () => { cancelled = true; };
  }, [refresh,page]);

  function reload() { setRefresh((n) => n + 1); }
  async function save() {
    if (!editing) return;
    setBusy('save'); setError('');
    try { await api.adminUpdateUser(editing, { name, email }); setEditing(null); reload(); }
    catch (e: unknown) { setError(e instanceof Error ? e.message : 'Save failed'); }
    finally { setBusy(''); }
  }
  async function toggleActive(u: UserRow) {
    const id = String(u.id ?? '');
    setBusy(id); setError('');
    try {
      if (u.is_active === false) await api.adminReactivateUser(id);
      else await api.adminDeactivateUser(id);
      reload();
    } catch (e: unknown) { setError(e instanceof Error ? e.message : 'Action failed'); }
    finally { setBusy(''); }
  }

  return (
    <AdminShell title="User Directory" subtitle="Manage users (edit, deactivate/reactivate)">
      {error && <div className="admin-error" style={{ marginBottom: 12 }}>{error}</div>}
      <div className="admin-grid-2">
        <div className="admin-card">
          <h2 className="admin-card-title" style={{ marginBottom: 14 }}>{editing ? 'Edit user' : 'Select a user'}</h2>
          <div className="admin-login-form">
            <label className="admin-field"><span>Name</span><input value={name} onChange={(e) => setName(e.target.value)} disabled={!editing} /></label>
            <label className="admin-field"><span>Email</span><input value={email} onChange={(e) => setEmail(e.target.value)} disabled={!editing} /></label>
            <div style={{ display:'flex', gap:8 }}>
              <button className="admin-primary-btn" disabled={!editing || busy==='save'} onClick={() => void save()}>{busy==='save' ? 'Saving…' : 'Save'}</button>
              {editing && <button className="admin-secondary-btn" onClick={() => setEditing(null)}>Cancel</button>}
            </div>
          </div>
        </div>
        <div className="admin-card" style={{ padding: 0 }}>
          {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading users…</span></div>}
          {status === 'forbidden' && <div className="state error">{error}</div>}
          {status === 'ready' && items.length === 0 && <div className="state">No users found.</div>}
          {items.map((u) => {
            const id = String(u.id ?? '');
            const roles = Array.isArray(u.roles) ? (u.roles as Array<{name?:string}|string>).map((r) => typeof r === 'string' ? r : r.name).filter(Boolean).join(', ') : '';
            return (
              <div className="row" key={id}>
                <div className="row-main">
                  <div className="row-title">{String(u.name ?? u.email ?? '')}</div>
                  <div className="row-sub">{String(u.email ?? '')}</div>
                  <div className="row-sub">{roles}</div>
                </div>
                <div style={{ display:'flex', gap:8, alignItems:'center' }}>
                  <button className="btn ghost" onClick={() => { setEditing(id); setName(String(u.name ?? '')); setEmail(String(u.email ?? '')); }} aria-label="Edit" title="Edit"><Icon p={editP} /></button>
                  <button className="btn ghost" disabled={busy===id} onClick={() => void toggleActive(u)}>{u.is_active === false ? 'Reactivate' : 'Deactivate'}</button>
                </div>
              </div>
            );
          })}
          <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
        </div>
      </div>
    </AdminShell>
  );
}
