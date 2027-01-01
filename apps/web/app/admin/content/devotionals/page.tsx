'use client';
import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';
type Row = Record<string, unknown>;
const Icon = ({ path }: { path: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={path}/></svg>);
const editIcon = "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z";
const delIcon = "M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";

export default function AdminDevotionalsPage() {
  const [items,setItems]=useState<Row[]>([]); const [status,setStatus]=useState<'loading'|'ready'|'error'|'forbidden'>('loading');
  const [error,setError]=useState(''); const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);
  const [editing,setEditing]=useState<string|null>(null); const [busy,setBusy]=useState(''); const [refresh,setRefresh]=useState(0);
  const [title,setTitle]=useState(''); const [summary,setSummary]=useState(''); const [body,setBody]=useState(''); const [imageUrl,setImageUrl]=useState(''); const [pubStatus,setPubStatus]=useState('draft');

  useEffect(()=>{ let c=false; (async()=>{ setStatus('loading'); try{ const r=await api.adminContentPaged('devotionals',page,20); if(!c){ setItems(r.items); setLastPage(Number((r.meta as Record<string,unknown>)?.last_page??1)||1); setStatus('ready'); }} catch(e:unknown){ if(!c){ if(e instanceof ApiError && (e.status===401||e.status===403)){setStatus('forbidden'); setError(e.message);} else {setStatus('error'); setError(e instanceof Error?e.message:'Failed');}} } })(); return ()=>{c=true}; },[page,refresh]);

  async function save(){ setBusy('save'); setError(''); try{ const payload={title,summary,body,image_url:imageUrl,publication_status:pubStatus}; if(editing) await api.adminUpdateDevotional(editing,payload); else await api.adminCreateDevotional(payload); setEditing(null); setTitle(''); setSummary(''); setBody(''); setImageUrl(''); setPubStatus('Draft'); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally{ setBusy(''); } }
  async function edit(id:string){ setBusy(id); try{ const d=await api.adminDevotional(id) as Row; setEditing(id); setTitle(String(d.title??'')); setSummary(String(d.summary??'')); setBody(String(d.body??'')); setImageUrl(String(d.image_url??'')); setPubStatus(String(d.publication_status??'Draft')); } catch(e:unknown){ setError(e instanceof Error?e.message:'Load failed'); } finally{ setBusy(''); } }
  async function remove(id:string){ if(!confirm('Delete devotional?')) return; setBusy(id); try{ await api.adminDeleteDevotional(id); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }
  async function onFile(file: File | null){ if(!file) return; setBusy('upload'); try{ const r=await api.adminUploadImage(file); setImageUrl(r.url);} catch(e:unknown){ setError(e instanceof Error?e.message:'Upload failed'); } finally{ setBusy(''); } }

  return <AdminShell title="Devotionals" subtitle="Create and manage devotionals.">
    {error && <div className="state error" style={{minHeight:0,marginBottom:12}}>{error}</div>}
    <div className="admin-card" style={{marginBottom:16}}>
      <h2 className="admin-card-title" style={{marginBottom:14}}>{editing?'Edit devotional':'New devotional'}</h2>
      <div className="admin-login-form">
        <label className="admin-field"><span>Title</span><input value={title} onChange={e=>setTitle(e.target.value)} /></label>
        <label className="admin-field"><span>Summary</span><input value={summary} onChange={e=>setSummary(e.target.value)} /></label>
        <label className="admin-field"><span>Body</span><textarea value={body} onChange={e=>setBody(e.target.value)} rows={8} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
        <label className="admin-field"><span>Status</span>
          <select value={pubStatus} onChange={e=>setPubStatus(e.target.value)} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}}>
            <option value="draft">draft</option>
            <option value="pending_review">pending_review</option>
            <option value="published">published</option>
            <option value="unpublished">unpublished</option>
            <option value="rejected">rejected</option>
          </select>
        </label>
        <div className="admin-field"><span>Cover image</span>
          <input type="file" accept="image/*" onChange={e=>void onFile(e.target.files?.[0] ?? null)} />
          {imageUrl && <div style={{marginTop:8, position:'relative', width:120}}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={imageUrl} alt="" style={{width:120,height:120,objectFit:'cover',borderRadius:10,border:'1px solid #eadfce'}} />
            <button className="btn ghost" type="button" style={{padding:'2px 6px',position:'absolute',top:4,right:4}} onClick={()=>setImageUrl('')}>×</button>
          </div>}
        </div>
        <div style={{display:'flex',gap:8}}>
          <button className="admin-primary-btn" disabled={busy==='save'||!title.trim()} onClick={()=>void save()}>{busy==='save'?'Saving…':(editing?'Update devotional':'Create devotional')}</button>
          {editing && <button className="admin-secondary-btn" onClick={()=>{setEditing(null);setTitle('');setSummary('');setBody('');setImageUrl('');}}>Cancel</button>}
        </div>
      </div>
    </div>
    {status==='loading' && <div className="state"><div className="spinner" /></div>}
    {status==='ready' && <div className="admin-card" style={{padding:0}}>
      {items.map((r,i)=>{ const id=String(r.id??i); return <div className="row" key={id}><div className="row-main"><div className="row-title">{String(r.title??'')}</div><div className="row-sub">{String(r.publication_status??'')}</div></div><div style={{display:'flex',gap:8}}><button className="btn ghost" aria-label="Edit" onClick={()=>void edit(id)}><Icon path={editIcon}/></button><button className="btn ghost" aria-label="Delete" onClick={()=>void remove(id)}><Icon path={delIcon}/></button></div></div>; })}
      <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
    </div>}
  </AdminShell>;
}
