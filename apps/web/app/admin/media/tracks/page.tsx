'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api } from '@/lib/api';

type Row = Record<string, unknown>;

export default function AdminTracksPage() {
  const [items, setItems] = useState<Row[]>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'>('loading');
  const [error, setError] = useState('');
  const [editing, setEditing] = useState<string | null>(null);
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [busy, setBusy] = useState('');
  const [refresh, setRefresh] = useState(0);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setStatus('loading');
      try {
        const res = await api.adminContent('tracks');
        if (!cancelled) { setItems(res); setStatus('ready'); }
      } catch (e: unknown) {
        if (!cancelled) { setError(e instanceof Error ? e.message : 'Failed to load'); setStatus('error'); }
      }
    })();
    return () => { cancelled = true; };
  }, [refresh]);

  function reload() { setRefresh((n) => n + 1); }
  async function save() {
    if (!editing) return;
    setBusy('save'); setError('');
    try { await api.adminUpdateTrack(editing, { title, description }); setEditing(null); setTitle(''); setDescription(''); reload(); }
    catch (e: unknown) { setError(e instanceof Error ? e.message : 'Save failed'); }
    finally { setBusy(''); }
  }
  async function remove(id: string) {
    if (!confirm('Delete this track/media?')) return;
    setBusy(id); setError('');
    try { await api.adminDeleteTrack(id); reload(); }
    catch (e: unknown) { setError(e instanceof Error ? e.message : 'Delete failed'); }
    finally { setBusy(''); }
  }

  return (
    <AdminShell title="Tracks" subtitle="Manage media tracks (edit metadata, delete)">
      {error && <div className="admin-error" style={{ marginBottom: 12 }}>{error}</div>}
      <div className="admin-grid-2">
        <div className="admin-card">
          <h2 className="admin-card-title" style={{ marginBottom: 14 }}>{editing ? 'Edit track' : 'Select a track to edit'}</h2>
          <div className="admin-login-form">
            <label className="admin-field"><span>Title</span><input value={title} onChange={(e) => setTitle(e.target.value)} disabled={!editing} /></label>
            <label className="admin-field"><span>Description</span><input value={description} onChange={(e) => setDescription(e.target.value)} disabled={!editing} /></label>
            <div style={{ display:'flex', gap:8 }}>
              <button className="admin-primary-btn" disabled={!editing || busy==='save'} onClick={() => void save()}>{busy==='save' ? 'Saving…' : 'Save'}</button>
              {editing && <button className="admin-secondary-btn" onClick={() => { setEditing(null); setTitle(''); setDescription(''); }}>Cancel</button>}
            </div>
          </div>
        </div>
        <div className="admin-card" style={{ padding: 0 }}>
          {status === 'loading' && <div className="state"><div className="spinner" /></div>}
          {status === 'ready' && items.length === 0 && <div className="state">No tracks found.</div>}
          {items.map((m) => {
            const id = String(m.id ?? '');
            return (
              <div className="row" key={id}>
                <div className="row-main">
                  <div className="row-title">{String(m.title ?? '')}</div>
                  <div className="row-sub">{String(m.media_type ?? '')} · {String(m.publication_status ?? '')} {m.duration_ms ? `· ${Math.round(Number(m.duration_ms)/1000)}s` : ''}</div>
                </div>
                <div style={{ display:'flex', gap:8 }}>
                  <button className="btn ghost" onClick={() => { setEditing(id); setTitle(String(m.title ?? '')); setDescription(String(m.description ?? '')); }}>Edit</button>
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
