'use client';
import { useEffect, useState } from 'react';
import { AdminShell } from '@/components/AdminShell';
import { api } from '@/lib/api';

type Row = Record<string, unknown>;
const Icon = ({ p }: { p: string }) => (<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d={p}/></svg>);
const editP="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"; const delP="M3 6h18M8 6V4h8v2M7 6l1 14h8l1-14";
export default function AdminPostsPage() {
  const [items, setItems] = useState<Row[]>([]);
  const [status, setStatus] = useState<'loading'|'ready'|'error'>('loading');
  const [error, setError] = useState('');
  const [editing, setEditing] = useState<string | null>(null);
  const [title, setTitle] = useState(''); const [body, setBody] = useState(''); const [excerpt, setExcerpt] = useState('');
  const [pub, setPub] = useState('draft'); const [images, setImages] = useState<Array<{image_url:string;caption?:string}>>([{image_url:''}]);
  const [busy, setBusy] = useState(''); const [refresh, setRefresh] = useState(0);
  const [page,setPage]=useState(1); const [lastPage,setLastPage]=useState(1);

  useEffect(() => { let c=false; (async()=>{ setStatus('loading'); try{ const r=await api.adminContentPaged('posts', page, 20); if(!c){ setItems(r.items); setLastPage(Number((r.meta as Record<string,unknown>)?.last_page ?? 1)||1); setStatus('ready'); }} catch(e:unknown){ if(!c){ setError(e instanceof Error?e.message:'Failed'); setStatus('error'); } } })(); return ()=>{c=true}; }, [refresh,page]);
  function reload(){ setRefresh(n=>n+1); }
  function startNew(){ setEditing(null); setTitle(''); setBody(''); setExcerpt(''); setPub('draft'); setImages([]); }
  async function edit(id:string){ setBusy(id); try{ const p = await api.adminGetPost(id) as Row; setEditing(id); setTitle(String(p.title??'')); setBody(String(p.body??'')); setExcerpt(String(p.excerpt??'')); setPub(String(p.publication_status??'draft')); const imgs = Array.isArray(p.images)?(p.images as Row[]).map(i=>({image_url:String(i.image_url??''), caption:String(i.caption??'')})) : []; setImages(imgs); } catch(e:unknown){ setError(e instanceof Error?e.message:'Failed'); } finally{ setBusy(''); } }
  async function save(){ setBusy('save'); setError(''); try{ const payload={title,body,excerpt,publication_status:pub,images:images.filter(i=>i.image_url.trim())}; if(editing) await api.adminUpdatePost(editing,payload); else await api.adminCreatePost(payload); startNew(); reload(); } catch(e:unknown){ setError(e instanceof Error?e.message:'Save failed'); } finally{ setBusy(''); } }
  async function remove(id:string){ if(!confirm('Delete post?')) return; setBusy(id); try{ await api.adminDeletePost(id); if(editing===id) startNew(); reload(); } catch(e:unknown){ setError(e instanceof Error?e.message:'Delete failed'); } finally{ setBusy(''); } }


  return (
    <AdminShell title="Posts" subtitle="Create and edit posts (title, body, featured images)">
      {error && <div className="admin-error" style={{marginBottom:12}}>{error}</div>}
      <div className="admin-grid-2">
        <div className="admin-card">
          <h2 className="admin-card-title" style={{marginBottom:14}}>{editing ? 'Edit post' : 'New post'}</h2>
          <div className="admin-login-form">
            <label className="admin-field"><span>Title</span><input value={title} onChange={e=>setTitle(e.target.value)} /></label>
            <label className="admin-field"><span>Excerpt</span><input value={excerpt} onChange={e=>setExcerpt(e.target.value)} /></label>
            <label className="admin-field"><span>Body</span><textarea value={body} onChange={e=>setBody(e.target.value)} rows={8} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}} /></label>
            <label className="admin-field"><span>Status</span><select value={pub} onChange={e=>setPub(e.target.value)} style={{padding:12,borderRadius:12,border:'1px solid rgba(255,255,255,0.12)',background:'#1A0D25',color:'#fff'}}><option value="draft">draft</option><option value="published">published</option></select></label>
            <div className="admin-field"><span>Featured images (upload)</span>
              <input type="file" accept="image/*" multiple onChange={async e=>{ const files=e.target.files; if(!files) return; setBusy('upload'); try{ const next=[...images.filter(i=>i.image_url.trim())]; for(const f of Array.from(files)){ const r=await api.adminUploadImage(f); next.push({image_url:r.url}); } setImages(next); } catch(err:unknown){ setError(err instanceof Error?err.message:'Upload failed'); } finally{ setBusy(''); e.target.value=''; } }} />
              <div style={{display:'flex',gap:8,flexWrap:'wrap',marginTop:8}}>
                {images.filter(i=>i.image_url.trim()).map((img,idx)=>(<div key={idx} style={{position:'relative'}}>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={img.image_url} alt="" style={{width:96,height:96,objectFit:'cover',borderRadius:10,border:'1px solid #eadfce'}} />
                  <button className="btn ghost" type="button" style={{padding:'2px 6px',position:'absolute',top:4,right:4}} onClick={()=>setImages(images.filter((_,i)=>i!==idx))}>×</button>
                </div>))}
              </div>
            </div>
            <div style={{display:'flex',gap:8}}><button className="admin-primary-btn" disabled={busy==='save'||!title.trim()} onClick={()=>void save()}>{busy==='save'?'Saving…':(editing?'Update post':'Create post')}</button>{editing && <button className="admin-secondary-btn" onClick={startNew}>Cancel</button>}</div>
          </div>
        </div>
        <div className="admin-card" style={{padding:0}}>
          {status==='loading' && <div className="state"><div className="spinner" /></div>}
          {items.map((p)=>{ const id=String(p.id??''); return (<div className="row" key={id}><div className="row-main"><div className="row-title">{String(p.title??'')}</div><div className="row-sub">{String(p.publication_status??'')}</div></div><div style={{display:'flex',gap:8}}><button className="btn ghost" disabled={busy===id} onClick={()=>void edit(id)} aria-label="Edit" title="Edit"><Icon p={editP} /></button><button className="btn ghost" disabled={busy===id} onClick={()=>void remove(id)} aria-label="Delete" title="Delete"><Icon p={delP} /></button></div></div>); })}
          <div style={{display:'flex',gap:8,padding:14,alignItems:'center'}}><button className="btn ghost" disabled={page<=1} onClick={()=>setPage(p=>p-1)}>Prev</button><span className="row-sub">Page {page} / {lastPage}</span><button className="btn ghost" disabled={page>=lastPage} onClick={()=>setPage(p=>p+1)}>Next</button></div>
        </div>
      </div>
    </AdminShell>
  );
}
