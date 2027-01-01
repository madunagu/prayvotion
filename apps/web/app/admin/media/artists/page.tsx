'use client';

import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';

type Row = Record<string, unknown>;
const Icon = ({ path }: { path: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={path}/></svg>);
const editIcon = "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z";
const delIcon = "M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";

export default function AdminArtistsPage() {
  const [items, setItems] = useState<Row[]>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'|'forbidden'>('loading');
  const [error, setError] = useState('');
  const [page, setPage] = useState(1); const [lastPage, setLastPage] = useState(1);
  const [name, setName] = useState(''); const [description, setDescription] = useState('');
  const [images, setImages] = useState<string[]>([]);
  const [editing, setEditing] = useState<string|null>(null);
  const [busy, setBusy] = useState(''); const [refresh, setRefresh] = useState(0);

  useEffect(() => { let c=false; (async()=>{ setStatus('loading'); try{ const r=await api.adminContentPaged('artists', page, 20); if(!c){ setItems(r.items); setLastPage(Number((r.meta as Record<string,unknown>)?.last_page ?? 1)||1); setStatus('ready'); }} catch(e:unknown){ if(!c){ if(e instanceof ApiError && (e.status===401||e.status===403)){setStatus('forbidden'); setError(e.message);} else {setStatus('error'); setError(e instanceof Error?e.message:'Failed');}} } })(); return ()=>{c=true}; }, [page,refresh]);

  async function save() {
    setBusy('save'); setError('');
    try {
      const body = { name, description, image_urls: images };
      if (editing) await api.adminUpdateArtist(editing, body); else await api.adminCreateArtist(body);
      setEditing(null); setName(''); setDescription(''); setImages([]); setRefresh(x=>x+1);
    } catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally { setBusy(''); }
  }
  async function edit(id:string){ setBusy(id); try{ const d=await api.adminArtist(id) as Row; setEditing(id); setName(String(d.name??'')); setDescription(String(d.description??'')); setImages(Array.isArray(d.images)? (d.images as Row[]).map(i=>String(i.image_url??'')).filter(Boolean):[]); } catch(e:unknown){ setError(e instanceof Error?e.message:'Load failed'); } finally{ setBusy(''); } }
  async function remove(id:string){ if(!confirm('Delete artist?')) return; setBusy(id); try{ await api.adminDeleteArtist(id); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }
  async function onFiles(files: FileList | null){ if(!files) return; setBusy('upload'); try{ const urls=[...images]; for(const f of Array.from(files)){ const r=await api.adminUploadImage(f); urls.push(r.url); } setImages(urls); } catch(e:unknown){ setError(e instanceof Error?e.message:'Upload failed'); } finally{ setBusy(''); } }

  return (
    <AdminShell title="Artists / Ministers" subtitle="Create and manage artists/ministers.">
      {error && <div className="state error" style={{minHeight:0, marginBottom:12}}>{error}</div>}
      <div className="admin-card" style={{marginBottom:16}}>
        <h2 className="admin-card-title" style={{marginBottom:14}}>{editing ? 'Edit artist / minister' : 'New artist / minister'}</h2>
        <div className="admin-login-form">
          <label className="admin-field"><span>Name</span><input value={name} onChange={e=>setName(e.target.value)} /></label>
          <label className="admin-field"><span>Description</span><textarea value={description} onChange={e=>setDescription(e.target.value)} rows={4} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
          <div className="admin-field"><span>Images (upload multiple)</span>
            <input type="file" accept="image/*" multiple onChange={e=>void onFiles(e.target.files)} />
            <div style={{display:'flex',gap:8,flexWrap:'wrap',marginTop:8}}>
              {images.map((u,i)=>(<div key={u+i} style={{position:'relative'}}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={u} alt="" style={{width:96,height:96,objectFit:'cover',borderRadius:10,border:'1px solid #eadfce'}} />
                <button className="btn ghost" type="button" style={{padding:'2px 6px',position:'absolute',top:4,right:4}} onClick={()=>setImages(images.filter((_,j)=>j!==i))}>×</button>
              </div>))}
            </div>
          </div>
          <div style={{display:'flex',gap:8}}>
            <button className="admin-primary-btn" disabled={busy==='save'||!name.trim()} onClick={()=>void save()}>{busy==='save'?'Saving…':(editing?'Update artist':'Create artist')}</button>
            {editing && <button className="admin-secondary-btn" onClick={()=>{setEditing(null);setName('');setDescription('');setImages([]);}}>Cancel</button>}
          </div>
        </div>
      </div>

      {status==='loading' && <div className="state"><div className="spinner" /></div>}
      {status==='forbidden' && <div className="admin-card"><div className="state error" style={{minHeight:0}}>{error}</div></div>}
      {status==='ready' && (
        <div className="admin-card" style={{padding:0}}>
          {items.length===0 && <div className="state">No artists found.</div>}
          {items.map((row, i)=>{ const id=String(row.id??i); return (
            <div className="row" key={id}>
              <div className="row-main">
                <div className="row-title">{String(row.name??'')}</div>
                <div className="row-sub">{String(row.description??'')}</div>
              </div>
              <div style={{display:'flex',gap:8}}>
                <button className="btn ghost" aria-label="Edit" title="Edit" disabled={busy===id} onClick={()=>void edit(id)}><Icon path={editIcon} /></button>
                <button className="btn ghost" aria-label="Delete" title="Delete" disabled={busy===id} onClick={()=>void remove(id)}><Icon path={delIcon} /></button>
              </div>
            </div>
          );})}
          <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}>
            <button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button>
            <span className="row-sub">Page {page} / {lastPage}</span>
            <button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button>
          </div>
        </div>
      )}
    </AdminShell>
  );
}
