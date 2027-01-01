'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api } from '@/lib/api';

type Org = Record<string, unknown>;
const Icon = ({ p }: { p: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={p}/></svg>);
const editP="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"; const delP="M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";

export default function AdminChurchesPage() {
  const [items, setItems] = useState<Org[]>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'>('loading');
  const [error, setError] = useState('');
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [editing, setEditing] = useState<string | null>(null);
  const [busy, setBusy] = useState('');
  const [refresh, setRefresh] = useState(0);
  const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      try {
        const res = await api.adminContentPaged('organisations', page, 20);
        if (!cancelled) { setItems(res.items as Org[]); setLastPage(Number((res.meta as Record<string,unknown>)?.last_page ?? 1)||1); setStatus('ready'); }
      } catch (e: unknown) {
        if (!cancelled) { setError(e instanceof Error ? e.message : 'Failed to load'); setStatus('error'); }
      }
    })();
    return () => { cancelled = true; };
  }, [refresh,page]);

  function reload() { setRefresh((n) => n + 1); }

  async function save() {
    setBusy('save'); setError('');
    try {
      if (editing) await api.adminUpdateOrganisation(editing, { name, description });
      else await api.adminCreateOrganisation({ name, description });
      setName(''); setDescription(''); setEditing(null); reload();
    } catch (e: unknown) { setError(e instanceof Error ? e.message : 'Save failed'); }
    finally { setBusy(''); }
  }
  async function remove(id: string) {
    if (!confirm('Delete this church/organisation?')) return;
    setBusy(id); setError('');
    try { await api.adminDeleteOrganisation(id); reload(); }
    catch (e: unknown) { setError(e instanceof Error ? e.message : 'Delete failed'); }
    finally { setBusy(''); }
  }

  return (
    <AdminShell title="Churches" subtitle="Create and manage churches/organisations">
      <div className="admin-grid-2">
        <div className="admin-card">
          <h2 className="admin-card-title" style={{ marginBottom: 14 }}>{editing ? 'Edit church' : 'Add church'}</h2>
          <div className="admin-login-form">
            <label className="admin-field"><span>Name</span><input value={name} onChange={(e) => setName(e.target.value)} /></label>
            <label className="admin-field"><span>Description</span><input value={description} onChange={(e) => setDescription(e.target.value)} /></label>
            {error && <div className="admin-error">{error}</div>}
            <div style={{ display:'flex', gap:8 }}>
              <button className="admin-primary-btn" disabled={busy==='save' || !name.trim()} onClick={() => void save()}>{busy==='save' ? 'Saving…' : (editing ? 'Update' : 'Create')}</button>
              {editing && <button className="admin-secondary-btn" onClick={() => { setEditing(null); setName(''); setDescription(''); }}>Cancel</button>}
            </div>
          </div>
        </div>
        <div className="admin-card" style={{ padding: 0 }}>
          {status === 'loading' && <div className="state"><div className="spinner" /></div>}
          {status === 'ready' && items.length === 0 && <div className="state">No churches yet.</div>}
          {items.map((o) => {
            const id = String(o.id ?? '');
            return (
              <div className="row" key={id}>
                <div className="row-main">
                  <div className="row-title">{String(o.name ?? '')}</div>
                  <div className="row-sub">{String(o.description ?? '')}</div>
                </div>
                <div style={{ display:'flex', gap:8 }}>
                  <button className="btn ghost" onClick={() => { setEditing(id); setName(String(o.name ?? '')); setDescription(String(o.description ?? '')); }} aria-label="Edit" title="Edit"><Icon p={editP} /></button>
                  <button className="btn ghost" disabled={busy===id} onClick={() => void remove(id)} aria-label="Delete" title="Delete"><Icon p={delP} /></button>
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
