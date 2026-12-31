'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { PageTopBar } from '@/components/PageTopBar';
import { api, ApiError } from '@/lib/api';

export default function AdminReviewPage({ params }: { params: Promise<{ id: string }> }) {
  const router = useRouter();
  const [id, setId] = useState('');
  const [data, setData] = useState<Record<string, unknown> | null>(null);
  const [status, setStatus] = useState<'loading' | 'ready' | 'error' | 'forbidden'>('loading');
  const [error, setError] = useState('');
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState('');

  async function load(submissionId: string) {
    setStatus('loading');
    try {
      const res = await api.adminReview(submissionId);
      setData(res as unknown as Record<string, unknown>);
      setStatus('ready');
    } catch (e: unknown) {
      if (e instanceof ApiError && (e.status === 401 || e.status === 403)) {
        setStatus('forbidden');
        setError(e.status === 401 ? 'Please sign in as an admin.' : 'You do not have permission to review submissions.');
      } else {
        setStatus('error');
        setError(e instanceof Error ? e.message : 'Could not load submission.');
      }
    }
  }

  useEffect(() => {
    (async () => {
      const p = await params;
      setId(p.id);
      await load(p.id);
    })();
  }, [params]);

  async function act(action: 'approve' | 'reject' | 'revision') {
    if (!id) return;
    if ((action === 'reject' || action === 'revision') && reason.trim().length < 3) {
      setError('A reason is required for reject/request revision.');
      return;
    }
    setBusy(action);
    setError('');
    try {
      if (action === 'approve') await api.approveReview(id);
      if (action === 'reject') await api.rejectReview(id, reason.trim());
      if (action === 'revision') await api.requestRevision(id, reason.trim());
      router.push('/admin');
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Action failed.');
    } finally {
      setBusy('');
    }
  }

  const submission = (data?.submission ?? {}) as Record<string, unknown>;
  const technical = (data?.technical ?? {}) as Record<string, unknown>;
  const previous = (data?.previous_reviews ?? []) as Array<Record<string, unknown>>;
  const title = String((submission.title as string) ?? (submission.media as Record<string, unknown> | undefined)?.title ?? `Submission ${id}`);

  return (
    <section className="page-with-topbar">
      <PageTopBar title="Review submission" subtitle={title} backHref="/admin" />
      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading submission…</span></div>}
      {status === 'forbidden' && <div className="card"><div className="state error" style={{ minHeight: 0 }}>{error}</div><p className="row-sub" style={{ marginTop: 10 }}><Link href="/login">Go to login</Link></p></div>}
      {status === 'error' && <div className="state error">{error}</div>}

      {status === 'ready' && (
        <div style={{ display: 'grid', gap: 18 }}>
          <div className="card">
            <h2 className="section-title" style={{ marginTop: 0 }}>Submission</h2>
            <div className="row-sub">ID: {id}</div>
            <div className="row-sub">Status: {String(submission.editorial_status ?? submission.status ?? '')}</div>
            <div className="row-sub">Owner: {String(submission.owner_id ?? (data?.uploader as Record<string, unknown> | undefined)?.id ?? '')}</div>
            {submission.description ? <p style={{ marginTop: 12 }}>{String(submission.description)}</p> : null}
          </div>

          <div className="card">
            <h2 className="section-title" style={{ marginTop: 0 }}>Technical</h2>
            <div className="row-sub">Original: {String(technical.original_filename ?? '—')}</div>
            <div className="row-sub">Renditions: {String(technical.rendition_count ?? '—')}</div>
            <div className="row-sub">Current transcript version: {String(technical.transcript_version ?? '—')}</div>
            {technical.probe ? <pre style={{ marginTop: 12, whiteSpace: 'pre-wrap', fontSize: 12, color: 'var(--muted)' }}>{JSON.stringify(technical.probe, null, 2)}</pre> : null}
          </div>

          <div className="card">
            <h2 className="section-title" style={{ marginTop: 0 }}>Decision</h2>
            <p className="row-sub">Admins cannot approve their own submissions. The API enforces authorization.</p>
            <div className="field" style={{ marginTop: 12 }}>
              <label>Reason (required for reject / request revision)</label>
              <textarea value={reason} onChange={(e) => setReason(e.target.value)} rows={4} placeholder="Explain what needs to change or why it was rejected" />
            </div>
            {error && <div className="state error" style={{ minHeight: 0, placeItems: 'start' }}>{error}</div>}
            <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap', marginTop: 12 }}>
              <button className="btn primary" disabled={!!busy} onClick={() => void act('approve')}>{busy === 'approve' ? 'Approving…' : 'Approve'}</button>
              <button className="btn ghost" disabled={!!busy} onClick={() => void act('revision')}>{busy === 'revision' ? 'Sending…' : 'Request revision'}</button>
              <button className="btn ghost" disabled={!!busy} onClick={() => void act('reject')}>{busy === 'reject' ? 'Rejecting…' : 'Reject'}</button>
            </div>
          </div>

          <div className="card">
            <h2 className="section-title" style={{ marginTop: 0 }}>Previous reviews</h2>
            {previous.length === 0 && <p className="row-sub">No previous reviews.</p>}
            {previous.map((r, i) => (
              <div className="row" key={i}>
                <div className="row-main">
                  <div className="row-title">{String(r.decision ?? '')}</div>
                  <div className="row-sub">{String(r.reason ?? '')}</div>
                  <div className="row-sub">{String(r.reviewed_at ?? '')}</div>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}
    </section>
  );
}
