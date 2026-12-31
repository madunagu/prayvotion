'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api } from '@/lib/api';

type Org = Record<string, unknown>;

export default function AdminChurchesPage() {
  const [items, setItems] = useState<Org[]>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'>('loading');
  const [error, setError] = useState('');
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [editing, setEditing] = useState<string | null>(null);
  const [busy, setBusy] = useState('');
  const [refresh, setRefresh] = useState(0);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      try {
        const res = await api.adminContent('organisations') as Org[];
        if (!cancelled) { setItems(res); setStatus('ready'); }
      } catch (e: unknown) {
        if (!cancelled) { setError(e instanceof Error ? e.message : 'Failed to load'); setStatus('error'); }
      }
    })();
    return () => { cancelled = true; };
  }, [refresh]);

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
                  <button className="btn ghost" onClick={() => { setEditing(id); setName(String(o.name ?? '')); setDescription(String(o.description ?? '')); }}>Edit</button>
                  <button className="btn ghost" disabled={busy===id} onClick={() => void remove(id)}>Delete</button>
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </AdminShell>
  );
}
