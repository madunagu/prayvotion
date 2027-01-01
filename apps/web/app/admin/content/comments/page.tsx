'use client';
import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api, ApiError } from '@/lib/api';
type Row = Record<string, unknown>;
const Icon = ({ path }: { path: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={path}/></svg>);
const editIcon = "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z";
const delIcon = "M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";

export default function AdminCommentsPage() {
  const [items,setItems]=useState<Row[]>([]); const [status,setStatus]=useState<'loading'|'ready'|'error'|'forbidden'>('loading');
  const [error,setError]=useState(''); const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);
  const [editing,setEditing]=useState<string|null>(null); const [busy,setBusy]=useState(''); const [refresh,setRefresh]=useState(0);
  const [body,setBody]=useState(''); const [hidden,setHidden]=useState(false);

  useEffect(()=>{ let c=false; (async()=>{ setStatus('loading'); try{ const r=await api.adminContentPaged('comments',page,20); if(!c){ setItems(r.items); setLastPage(Number((r.meta as Record<string,unknown>)?.last_page??1)||1); setStatus('ready'); }} catch(e:unknown){ if(!c){ if(e instanceof ApiError && (e.status===401||e.status===403)){setStatus('forbidden'); setError(e.message);} else {setStatus('error'); setError(e instanceof Error?e.message:'Failed');}} } })(); return ()=>{c=true}; },[page,refresh]);
  async function save(){ if(!editing) return; setBusy('save'); setError(''); try{ await api.adminUpdateComment(editing,{body,is_hidden:hidden}); setEditing(null); setBody(''); setHidden(false); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally{ setBusy(''); } }
  function editRow(r:Row){ setEditing(String(r.id??'')); setBody(String(r.body??'')); setHidden(Boolean(r.is_hidden)); }
  async function remove(id:string){ if(!confirm('Delete comment?')) return; setBusy(id); try{ await api.adminDeleteComment(id); setRefresh(x=>x+1);} catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }

  return <AdminShell title="Comments" subtitle="Moderate and manage comments.">
    {error && <div className="state error" style={{minHeight:0,marginBottom:12}}>{error}</div>}
    {editing && <div className="admin-card" style={{marginBottom:16}}>
      <h2 className="admin-card-title" style={{marginBottom:14}}>Edit comment</h2>
      <div className="admin-login-form">
        <label className="admin-field"><span>Comment</span><textarea value={body} onChange={e=>setBody(e.target.value)} rows={5} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
        <label style={{display:'flex',gap:8,alignItems:'center',color:'#fff'}}><input type="checkbox" checked={hidden} onChange={e=>setHidden(e.target.checked)} /> Hidden</label>
        <div style={{display:'flex',gap:8}}>
          <button className="admin-primary-btn" disabled={busy==='save'} onClick={()=>void save()}>{busy==='save'?'Saving…':'Update comment'}</button>
          <button className="admin-secondary-btn" onClick={()=>{setEditing(null);setBody('');}}>Cancel</button>
        </div>
      </div>
    </div>}
    {status==='loading' && <div className="state"><div className="spinner" /></div>}
    {status==='ready' && <div className="admin-card" style={{padding:0}}>
      {items.map((r,i)=>{ const id=String(r.id??i); return <div className="row" key={id}><div className="row-main"><div className="row-title">{String(r.body??'').slice(0,80) || '(empty)'}</div><div className="row-sub">{String(r.commentable_type??'')} · {String(r.user_id??'')} {r.is_hidden?'· hidden':''}</div></div><div style={{display:'flex',gap:8}}><button className="btn ghost" aria-label="Edit" onClick={()=>editRow(r)}><Icon path={editIcon}/></button><button className="btn ghost" aria-label="Delete" onClick={()=>void remove(id)}><Icon path={delIcon}/></button></div></div>; })}
      <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
    </div>}
  </AdminShell>;
}
