'use client';
import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { AdminMultiSelect } from '@/components/AdminMultiSelect';
import { api } from '@/lib/api';
type Row = Record<string, unknown>;
const Icon = ({ p }: { p: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={p}/></svg>);
const editP="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"; const delP="M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";
type Opt = {id:string;label:string};

export default function AdminTracksPage() {
  const [items,setItems]=useState<Row[]>([]); const [artists,setArtists]=useState<Opt[]>([]); const [cats,setCats]=useState<Opt[]>([]);
  const [status,setStatus]=useState<'loading'|'ready'|'error'>('loading'); const [error,setError]=useState('');
  const [editing,setEditing]=useState<string|null>(null); const [title,setTitle]=useState(''); const [description,setDescription]=useState(''); const [lyrics,setLyrics]=useState('');
  const [artistIds,setArtistIds]=useState<string[]>([]); const [categoryIds,setCategoryIds]=useState<string[]>([]); const [thumbnail,setThumbnail]=useState('');
  const [busy,setBusy]=useState(''); const [refresh,setRefresh]=useState(0);
  const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);

  useEffect(()=>{ let c=false; (async()=>{ setStatus('loading'); try{
    const [m,a,ca]=await Promise.all([api.adminContentPaged('tracks', page, 20), api.adminContent('artists'), api.adminContent('categories')]);
    if(!c){ setItems(m.items); setLastPage(Number((m.meta as Record<string,unknown>)?.last_page ?? 1) || 1); setArtists((a as Row[]).map(x=>({id:String(x.id),label:String(x.name)}))); setCats((ca as Row[]).map(x=>({id:String(x.id),label:String(x.name)}))); setStatus('ready'); }
  } catch(e:unknown){ if(!c){ setError(e instanceof Error?e.message:'Failed'); setStatus('error'); } } })(); return ()=>{c=true}; },[refresh]);
  function reload(){ setRefresh(n=>n+1); }
  async function edit(id:string){ setBusy(id); try{ const d=await api.adminGetTrack(id) as Record<string, unknown>; const media=d.media as Row; setEditing(id); setTitle(String(media.title??'')); setDescription(String(media.description??'')); setArtistIds(Array.isArray(media.artists)?(media.artists as Row[]).map(x=>String(x.id)):[]); setCategoryIds(Array.isArray(d.categories)?(d.categories as Row[]).map(x=>String(x.id)):[]); const tr=d.transcript as Row|null; const segs = tr && Array.isArray((tr as Row).segments) ? ((tr as Row).segments as Row[]).map(s=>String(s.text??'')).join('\n') : ''; setLyrics(segs); const thumb=d.thumbnail as Row|null; setThumbnail(String(thumb?.object_key ?? thumb?.url ?? '')); } catch(e:unknown){ setError(e instanceof Error?e.message:'Failed'); } finally{ setBusy(''); } }
  async function save(){ if(!editing) return; setBusy('save'); setError(''); try{ await api.adminUpdateTrackFull(editing,{title,description,artist_ids:artistIds,category_ids:categoryIds,lyrics}); reload(); } catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally{ setBusy(''); } }
  async function remove(id:string){ if(!confirm('Delete this track/media?')) return; setBusy(id); try{ await api.adminDeleteTrack(id); if(editing===id) setEditing(null); reload(); } catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }

  return (
    <AdminShell title="Tracks" subtitle="Edit media (featured artists, lyrics, categories/tags, metadata)">
      {error && <div className="admin-error" style={{marginBottom:12}}>{error}</div>}
      <div className="admin-grid-2">
        <div className="admin-card">
          <h2 className="admin-card-title" style={{marginBottom:14}}>{editing?'Edit track':'Select a track'}</h2>
          <div className="admin-login-form">
            <label className="admin-field"><span>Title</span><input value={title} onChange={e=>setTitle(e.target.value)} disabled={!editing} /></label>
            <label className="admin-field"><span>Description</span><textarea value={description} onChange={e=>setDescription(e.target.value)} rows={4} disabled={!editing} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
            <AdminMultiSelect label="Featured artists" options={artists} value={artistIds} onChange={setArtistIds} placeholder="Search artists..." />
            <AdminMultiSelect label="Categories / tags" options={cats} value={categoryIds} onChange={setCategoryIds} placeholder="Search categories..." />
            <label className="admin-field"><span>Lyrics (one line per segment)</span><textarea value={lyrics} onChange={e=>setLyrics(e.target.value)} rows={10} disabled={!editing} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
            {thumbnail && <div className="admin-muted">Thumbnail: {thumbnail}</div>}
            <div style={{display:'flex',gap:8}}><button className="admin-primary-btn" disabled={!editing||busy==='save'} onClick={()=>void save()}>{busy==='save'?'Saving…':'Save'}</button>{editing && <button className="admin-secondary-btn" onClick={()=>setEditing(null)}>Cancel</button>}</div>
          </div>
        </div>
        <div className="admin-card" style={{padding:0}}>
          {status==='loading' && <div className="state"><div className="spinner" /></div>}
          {items.map((m)=>{ const id=String(m.id??''); return (<div className="row" key={id}><div className="row-main"><div className="row-title">{String(m.title??'')}</div><div className="row-sub">{String(m.media_type??'')} · {String(m.publication_status??'')}</div></div><div style={{display:'flex',gap:8}}><button className="btn ghost" disabled={busy===id} onClick={()=>void edit(id)} aria-label="Edit" title="Edit"><Icon p={editP} /></button><button className="btn ghost" disabled={busy===id} onClick={()=>void remove(id)} aria-label="Delete" title="Delete"><Icon p={delP} /></button></div></div>); })}
          <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
        </div>
      </div>
    </AdminShell>
  );
}
