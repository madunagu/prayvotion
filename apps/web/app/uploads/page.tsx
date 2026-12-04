'use client';

import { useState } from 'react';
import { api, ApiError } from '@/lib/api';

export default function UploadsPage() {
  const [file, setFile] = useState<File | null>(null);
  const [status, setStatus] = useState('');
  const [uploads, setUploads] = useState<Array<Record<string, unknown>>>([]);
  const [submissions, setSubmissions] = useState<Array<Record<string, unknown>>>([]);
  const [tab, setTab] = useState<'uploads' | 'submissions'>('uploads');

  async function load() {
    try {
      setUploads(await api.uploads());
      setSubmissions(await api.submissions());
    } catch { /* auth required */ }
  }

  async function startUpload() {
    if (!file) return;
    setStatus('Requesting upload session…');
    const ext = file.name.split('.').pop()?.toLowerCase();
    const video = ['mp4', 'mov', 'm4v'].includes(ext ?? '');
    try {
      const session = await api.createUpload({
        idempotency_key: `${Date.now()}`,
        type: video ? 'video' : 'audio',
        original_filename: file.name,
        mime: file.type || (video ? 'video/mp4' : 'audio/mpeg'),
        size: file.size,
      });
      setStatus(`Session ${String(session.id)} created. Direct byte upload requires signed object storage; the local dev adapter cannot serve it.`);
      await load();
    } catch (e: unknown) {
      setStatus(e instanceof ApiError ? e.message : 'Upload could not start.');
    }
  }

  return (
    <section>
      <h1 className="page-title">My Uploads</h1>
      <p className="page-subtitle">Uploads stay private until approved. Reached from Profile → My Uploads.</p>
      <div className="card">
        <input type="file" accept="audio/*,video/*" onChange={(e) => setFile(e.target.files?.[0] ?? null)} />
        <button className="btn primary" style={{ marginLeft: 12 }} onClick={startUpload} disabled={!file}>Start upload</button>
        {status && <p className="row-sub" style={{ marginTop: 10 }}>{status}</p>}
      </div>
      <div style={{ display: 'flex', gap: 8, margin: '18px 0' }}>
        <button className={`chip ${tab === 'uploads' ? 'active' : ''}`} onClick={() => { setTab('uploads'); void load(); }}>Uploads</button>
        <button className={`chip ${tab === 'submissions' ? 'active' : ''}`} onClick={() => { setTab('submissions'); void load(); }}>Submissions</button>
      </div>
      <div className="card fade-in" style={{ padding: 0 }}>
        {(tab === 'uploads' ? uploads : submissions).map((item, i) => (
          <div className="row" key={String(item.id ?? i)}>
            <div className="row-main">
              <div className="row-title">{String(item.original_filename ?? item.title ?? item.id ?? 'Item')}</div>
              <div className="row-sub">{String(item.state ?? item.editorial_status ?? 'unknown')}</div>
            </div>
            {tab === 'submissions' && item.editorial_status === 'awaiting_details' && (
              <button className="btn ghost" onClick={async () => { await api.submitSubmission(String(item.id)); await load(); }}>Submit</button>
            )}
          </div>
        ))}
      </div>
    </section>
  );
}
