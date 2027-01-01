'use client';

import { useEffect, useState } from 'react';
import { api, ApiError } from '@/lib/api';

type Row = Record<string, unknown>;

export default function UploadsPage() {
  const [file, setFile] = useState<File | null>(null);
  const [status, setStatus] = useState('');
  const [busy, setBusy] = useState(false);
  const [uploads, setUploads] = useState<Row[]>([]);
  const [submissions, setSubmissions] = useState<Row[]>([]);
  const [tab, setTab] = useState<'uploads' | 'submissions'>('submissions');

  const [refresh, setRefresh] = useState(0);
  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const [u, s] = await Promise.all([api.uploads().catch(() => []), api.submissions().catch(() => [])]);
        if (!cancelled) { setUploads(u as Row[]); setSubmissions(s as Row[]); }
      } catch { /* auth required */ }
    })();
    return () => { cancelled = true; };
  }, [refresh]);

  function load() { setRefresh((n) => n + 1); }

  async function startUpload() {
    if (!file) return;
    setBusy(true);
    setStatus('Requesting upload session…');
    const ext = file.name.split('.').pop()?.toLowerCase();
    const video = ['mp4', 'mov', 'm4v', 'webm'].includes(ext ?? '');
    try {
      const session = await api.createUpload({
        idempotency_key: crypto.randomUUID(),
        type: video ? 'video' : 'audio',
        original_filename: file.name,
        mime: file.type || (video ? 'video/mp4' : 'audio/mpeg'),
        size: file.size,
      }) as Row;

      const sessionId = String(session.id);
      const partSize = Number(session.part_size || 5 * 1024 * 1024);
      const totalParts = Number(session.total_parts || Math.ceil(file.size / partSize));
      const completedParts: Array<{ part_number: number; etag: string }> = [];

      for (let from = 1; from <= totalParts; from += 50) {
        const count = Math.min(50, totalParts - from + 1);
        setStatus(`Signing parts ${from}-${from + count - 1} of ${totalParts}…`);
        const signed = await api.signUpload(sessionId, from, count);
        const raw = signed.data.part_urls as unknown;
        const partUrls: Array<{ part_number: number; url: string }> = Array.isArray(raw)
          ? raw as Array<{ part_number: number; url: string }>
          : Object.entries(raw as Record<string, string>).map(([k, v]) => ({ part_number: Number(k), url: String(v) }));
        for (const p of partUrls) {
          const start = (p.part_number - 1) * partSize;
          const end = Math.min(start + partSize, file.size);
          const chunk = file.slice(start, end);
          setStatus(`Uploading part ${p.part_number}/${totalParts}…`);
          const res = await fetch(p.url, { method: 'PUT', body: chunk });
          if (!res.ok) throw new Error(`Part ${p.part_number} upload failed (${res.status}).`);
          const etag = (res.headers.get('ETag') || res.headers.get('etag') || '').replaceAll('"', '');
          if (!etag) throw new Error(`Missing ETag for part ${p.part_number}.`);
          completedParts.push({ part_number: p.part_number, etag });
        }
      }

      setStatus('Completing upload…');
      await api.completeUpload(sessionId, completedParts);
      setStatus('Processing upload (probe/thumbnail/transcription/draft)…');
      await api.processUpload(sessionId);
      setStatus('Upload complete. A draft submission was created — submit it for review below.');
      setFile(null);
      await load();
      setTab('submissions');
    } catch (e: unknown) {
      setStatus(e instanceof ApiError ? e.message : (e instanceof Error ? e.message : 'Upload could not start.'));
    } finally {
      setBusy(false);
    }
  }

  return (
    <section>
      <h1 className="page-title">My Uploads</h1>
      <p className="page-subtitle">Uploads are private until reviewed/approved. After processing, submit the draft submission for admin review.</p>
      <div className="card">
        <input type="file" accept="audio/*,video/*" onChange={(e) => setFile(e.target.files?.[0] ?? null)} />
        <button className="btn primary" style={{ marginLeft: 12 }} onClick={() => void startUpload()} disabled={!file || busy}>{busy ? 'Uploading…' : 'Upload'}</button>
        {status && <p className="row-sub" style={{ marginTop: 10 }}>{status}</p>}
      </div>
      <div style={{ display: 'flex', gap: 8, margin: '18px 0' }}>
        <button className={`chip ${tab === 'uploads' ? 'active' : ''}`} onClick={() => { setTab('uploads'); void load(); }}>Uploads</button>
        <button className={`chip ${tab === 'submissions' ? 'active' : ''}`} onClick={() => { setTab('submissions'); void load(); }}>Submissions</button>
      </div>
      <div className="card fade-in" style={{ padding: 0 }}>
        {(tab === 'uploads' ? uploads : submissions).length === 0 && <div className="state">No {tab} yet.</div>}
        {(tab === 'uploads' ? uploads : submissions).map((item, i) => (
          <div className="row" key={String(item.id ?? i)}>
            <div className="row-main">
              <div className="row-title">{String(item.original_filename ?? item.title ?? item.id ?? 'Item')}</div>
              <div className="row-sub">
                {String(item.state ?? item.editorial_status ?? 'unknown')}
                {tab === 'uploads' && item.state === 'created' ? ' · incomplete (session created, file was never uploaded). Please re-upload.' : ''}
                {tab === 'uploads' && item.state === 'completed' ? ' · uploaded; processing/draft creation may still be needed.' : ''}
              </div>
            </div>
            {tab === 'submissions' && (item.editorial_status === 'draft' || item.editorial_status === 'ready_for_submission' || item.editorial_status === 'awaiting_details') && (
              <button className="btn ghost" onClick={async () => { await api.submitSubmission(String(item.id)); await load(); }}>Submit for review</button>
            )}
          </div>
        ))}
      </div>
    </section>
  );
}
