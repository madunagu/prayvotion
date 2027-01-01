'use client';
import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { AdminMultiSelect } from '@/components/AdminMultiSelect';
import { api } from '@/lib/api';
type Row = Record<string, unknown>;
const Icon = ({ p }: { p: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={p}/></svg>);
const editP="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"; const delP="M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";
type Opt = {id:string;label:string};

export default function AdminEventsPage() {
  const [items,setItems]=useState<Row[]>([]); const [artists,setArtists]=useState<Opt[]>([]); const [orgs,setOrgs]=useState<Opt[]>([]); const [cats,setCats]=useState<Opt[]>([]);
  const [status,setStatus]=useState<'loading'|'ready'|'error'>('loading'); const [error,setError]=useState('');
  const [editing,setEditing]=useState<string|null>(null); const [name,setName]=useState(''); const [description,setDescription]=useState('');
  const [startsAt,setStartsAt]=useState(''); const [endsAt,setEndsAt]=useState(''); const [venueId,setVenueId]=useState('');
  const [artistIds,setArtistIds]=useState<string[]>([]); const [orgIds,setOrgIds]=useState<string[]>([]); const [categoryIds,setCategoryIds]=useState<string[]>([]);
  const [busy,setBusy]=useState(''); const [refresh,setRefresh]=useState(0);
  const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);

  useEffect(()=>{ let c=false; (async()=>{ setStatus('loading'); try{
    const [ev,a,o,ca]=await Promise.all([api.adminContentPaged('events', page, 20), api.adminContent('artists'), api.adminContent('organisations'), api.adminContent('categories')]);
    if(!c){ setItems(ev.items); setLastPage(Number((ev.meta as Record<string,unknown>)?.last_page ?? 1)||1); setArtists((a as Row[]).map(x=>({id:String(x.id),label:String(x.name)}))); setOrgs((o as Row[]).map(x=>({id:String(x.id),label:String(x.name)}))); setCats((ca as Row[]).map(x=>({id:String(x.id),label:String(x.name)}))); setStatus('ready'); }
  } catch(e:unknown){ if(!c){ setError(e instanceof Error?e.message:'Failed'); setStatus('error'); } } })(); return ()=>{c=true}; },[refresh]);
  function reload(){ setRefresh(n=>n+1); }
  function startNew(){ setEditing(null); setName(''); setDescription(''); setStartsAt(''); setEndsAt(''); setVenueId(''); setArtistIds([]); setOrgIds([]); setCategoryIds([]); }
  async function edit(id:string){ setBusy(id); try{ const d=await api.adminGetEvent(id) as Record<string, unknown>; const ev=(d.event ?? {}) as Row; const catsArr=(d.categories ?? []) as Row[]; setEditing(id); setName(String(ev.name??'')); setDescription(String(ev.description??'')); setStartsAt(String(ev.starts_at??'').slice(0,16)); setEndsAt(String(ev.ends_at??'').slice(0,16)); setVenueId(String(ev.venue_id??'')); setArtistIds(Array.isArray(ev.artists)?(ev.artists as Row[]).map(x=>String(x.id)):[]); setOrgIds(Array.isArray(ev.organisations)?(ev.organisations as Row[]).map(x=>String(x.id)):[]); setCategoryIds(Array.isArray(catsArr)?catsArr.map(x=>String(x.id)):[]); } catch(e:unknown){ setError(e instanceof Error?e.message:'Failed'); } finally{ setBusy(''); } }
  async function save(){ setBusy('save'); setError(''); try{ const payload={name,description,starts_at:startsAt||null,ends_at:endsAt||null,venue_id:venueId||null,artist_ids:artistIds,organisation_ids:orgIds,category_ids:categoryIds}; if(editing) await api.adminUpdateEvent(editing,payload); else await api.adminCreateEvent(payload); startNew(); reload(); } catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally{ setBusy(''); } }
  async function remove(id:string){ if(!confirm('Delete event?')) return; setBusy(id); try{ await api.adminDeleteEvent(id); if(editing===id) startNew(); reload(); } catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }

  return (
    <AdminShell title="Events" subtitle="Edit events (schedule, featured artists, church/organisation, categories)">
      {error && <div className="admin-error" style={{marginBottom:12}}>{error}</div>}
      <div className="admin-grid-2">
        <div className="admin-card">
          <h2 className="admin-card-title" style={{marginBottom:14}}>{editing?'Edit event':'New event'}</h2>
          <div className="admin-login-form">
            <label className="admin-field"><span>Name</span><input value={name} onChange={e=>setName(e.target.value)} /></label>
            <label className="admin-field"><span>Description</span><textarea value={description} onChange={e=>setDescription(e.target.value)} rows={5} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
            <label className="admin-field"><span>Starts at</span><input type="datetime-local" value={startsAt} onChange={e=>setStartsAt(e.target.value)} /></label>
            <label className="admin-field"><span>Ends at</span><input type="datetime-local" value={endsAt} onChange={e=>setEndsAt(e.target.value)} /></label>
            <label className="admin-field"><span>Venue ID (location)</span><input value={venueId} onChange={e=>setVenueId(e.target.value)} placeholder="Venue ID" /></label>
            <AdminMultiSelect label="Featured artists" options={artists} value={artistIds} onChange={setArtistIds} placeholder="Search artists..." />
            <AdminMultiSelect label="Church / Organisation" options={orgs} value={orgIds} onChange={setOrgIds} placeholder="Search churches..." />
            <AdminMultiSelect label="Categories / tags" options={cats} value={categoryIds} onChange={setCategoryIds} placeholder="Search categories..." />
            <div style={{display:'flex',gap:8}}><button className="admin-primary-btn" disabled={busy==='save'||!name.trim()} onClick={()=>void save()}>{busy==='save'?'Saving…':(editing?'Update event':'Create event')}</button>{editing && <button className="admin-secondary-btn" onClick={startNew}>Cancel</button>}</div>
          </div>
        </div>
        <div className="admin-card" style={{padding:0}}>
          {status==='loading' && <div className="state"><div className="spinner" /></div>}
          {items.map((ev)=>{ const id=String(ev.id??''); return (<div className="row" key={id}><div className="row-main"><div className="row-title">{String(ev.name??'')}</div><div className="row-sub">{String(ev.starts_at??'No date')}{Array.isArray(ev.organisations)&&ev.organisations.length?` · ${(ev.organisations as Row[]).map(o=>String(o.name)).join(', ')}`:''}</div></div><div style={{display:'flex',gap:8}}><button className="btn ghost" disabled={busy===id} onClick={()=>void edit(id)} aria-label="Edit" title="Edit"><Icon p={editP} /></button><button className="btn ghost" disabled={busy===id} onClick={()=>void remove(id)} aria-label="Delete" title="Delete"><Icon p={delP} /></button></div></div>); })}
          <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
        </div>
      </div>
    </AdminShell>
  );
}
