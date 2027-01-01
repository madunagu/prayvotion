'use client';
import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';
type Row = Record<string, unknown>;
const Icon = ({ path }: { path: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={path}/></svg>);
const editIcon = "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z";
const delIcon = "M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";

export default function AdminPlaylistsPage() {
  const [items,setItems]=useState<Row[]>([]); const [status,setStatus]=useState<'loading'|'ready'|'error'|'forbidden'>('loading');
  const [error,setError]=useState(''); const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);
  const [editing,setEditing]=useState<string|null>(null); const [busy,setBusy]=useState(''); const [refresh,setRefresh]=useState(0);
  const [title,setTitle]=useState(''); const [description,setDescription]=useState(''); const [visibility,setVisibility]=useState('private');

  useEffect(()=>{ let c=false; (async()=>{ setStatus('loading'); try{ const r=await api.adminContentPaged('playlists',page,20); if(!c){ setItems(r.items); setLastPage(Number((r.meta as Record<string,unknown>)?.last_page??1)||1); setStatus('ready'); }} catch(e:unknown){ if(!c){ if(e instanceof ApiError && (e.status===401||e.status===403)){setStatus('forbidden'); setError(e.message);} else {setStatus('error'); setError(e instanceof Error?e.message:'Failed');}} } })(); return ()=>{c=true}; },[page,refresh]);
  async function save(){ setBusy('save'); setError(''); try{ const payload={title,description,visibility}; if(editing) await api.adminUpdatePlaylist(editing,payload); else await api.adminCreatePlaylist(payload); setEditing(null); setTitle(''); setDescription(''); setVisibility('private'); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally{ setBusy(''); } }
  async function edit(id:string){ setBusy(id); try{ const d=await api.adminPlaylist(id) as Row; setEditing(id); setTitle(String(d.title??'')); setDescription(String(d.description??'')); setVisibility(String(d.visibility??'private')); } catch(e:unknown){ setError(e instanceof Error?e.message:'Load failed'); } finally{ setBusy(''); } }
  async function remove(id:string){ if(!confirm('Delete playlist?')) return; setBusy(id); try{ await api.adminDeletePlaylist(id); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }

  return <AdminShell title="Playlists" subtitle="Create and manage playlists.">
    {error && <div className="state error" style={{minHeight:0,marginBottom:12}}>{error}</div>}
    <div className="admin-card" style={{marginBottom:16}}>
      <h2 className="admin-card-title" style={{marginBottom:14}}>{editing?'Edit playlist':'New playlist'}</h2>
      <div className="admin-login-form">
        <label className="admin-field"><span>Title</span><input value={title} onChange={e=>setTitle(e.target.value)} /></label>
        <label className="admin-field"><span>Description</span><textarea value={description} onChange={e=>setDescription(e.target.value)} rows={4} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
        <label className="admin-field"><span>Visibility</span>
          <select value={visibility} onChange={e=>setVisibility(e.target.value)} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}}>
            <option value="private">private</option><option value="public">public</option><option value="unlisted">unlisted</option>
          </select>
        </label>
        <div style={{display:'flex',gap:8}}>
          <button className="admin-primary-btn" disabled={busy==='save'||!title.trim()} onClick={()=>void save()}>{busy==='save'?'Saving…':(editing?'Update playlist':'Create playlist')}</button>
          {editing && <button className="admin-secondary-btn" onClick={()=>{setEditing(null);setTitle('');setDescription('');}}>Cancel</button>}
        </div>
      </div>
    </div>
    {status==='loading' && <div className="state"><div className="spinner" /></div>}
    {status==='ready' && <div className="admin-card" style={{padding:0}}>
      {items.map((r,i)=>{ const id=String(r.id??i); return <div className="row" key={id}><div className="row-main"><div className="row-title">{String(r.title??'')}</div><div className="row-sub">{String(r.visibility??'')} · {String(r.items_count??0)} items</div></div><div style={{display:'flex',gap:8}}><button className="btn ghost" aria-label="Edit" onClick={()=>void edit(id)}><Icon path={editIcon}/></button><button className="btn ghost" aria-label="Delete" onClick={()=>void remove(id)}><Icon path={delIcon}/></button></div></div>; })}
      <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
    </div>}
  </AdminShell>;
}
