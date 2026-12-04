'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api, ApiError } from '@/lib/api';
import type { FeedItem } from '@/lib/types';

type LoadState = 'loading' | 'success' | 'error' | 'offline';

export default function HomePage() {
  const [items, setItems] = useState<FeedItem[]>([]);
  const [status, setStatus] = useState<LoadState>('loading');
  const [error, setError] = useState('');
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      setStatus('loading');
      try {
        const data = await api.home(1, 20);
        if (cancelled) return;
        setItems(data);
        setStatus('success');
      } catch (e: unknown) {
        if (cancelled) return;
        setStatus(e instanceof ApiError && e.status === 401 ? 'error' : e instanceof ApiError && e.status === 0 ? 'offline' : 'error');
        setError(e instanceof Error ? e.message : 'Could not load your feed.');
      }
    }
    load();
    return () => { cancelled = true; };
  }, [attempt]);

  return (
    <section>
      <h1 className="page-title">Good to see you</h1>
      <p className="page-subtitle">Personalised discovery, continue listening, recommendations and trending media.</p>

      <div style={{ display: 'flex', gap: 8, marginBottom: 18 }}>
        <button className="btn ghost" onClick={() => setAttempt((n) => n + 1)}>Refresh</button>
        <Link className="btn primary" href="/search">Find something to play</Link>
      </div>

      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading your feed…</span></div>}
      {status === 'offline' && <div className="state error" role="alert">You appear to be offline.</div>}
      {status === 'error' && (
        <div className="state error" role="alert">
          <span>{error}</span>
          <button className="btn ghost" onClick={() => setAttempt((n) => n + 1)}>Retry</button>
        </div>
      )}
      {status === 'success' && items.length === 0 && <div className="state">Nothing yet. Try searching or uploading.</div>}

      <h2 className="section-title">For you</h2>
      <div className="card fade-in" style={{ padding: 0 }}>
        {items.map((item) => (
          <div className="row" key={item.media_id}>
            <div className="row-main">
              <Link href={`/media/${item.media_id}`} className="row-title">{item.title}</Link>
              <div className="row-sub">{item.reasons.join(' · ')}</div>
            </div>
            <Link className="btn ghost" href={`/media/${item.media_id}`}>Play</Link>
          </div>
        ))}
      </div>
    </section>
  );
}
