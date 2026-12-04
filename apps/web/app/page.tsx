'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { FeedItem } from '@/lib/types';

type LoadState = 'loading' | 'success' | 'error' | 'offline';

export default function HomePage() {
  const [items, setItems] = useState<FeedItem[]>([]);
  const [status, setStatus] = useState<LoadState>('loading');

  useEffect(() => {
    let cancelled = false;
    api
      .home(1, 20)
      .then((data) => {
        if (cancelled) return;
        setItems(data);
        setStatus('success');
      })
      .catch((error) => {
        if (cancelled) return;
        setStatus(error?.status === 0 ? 'offline' : 'error');
      });
    return () => {
      cancelled = true;
    };
  }, []);

  return (
    <section>
      <h1>Home</h1>
      <p>Personalised discovery, continue listening, recommendations and trending media.</p>

      {status === 'loading' && <p>Loading…</p>}
      {status === 'offline' && <p role="alert">You appear to be offline. Downloaded content remains available.</p>}
      {status === 'error' && <p role="alert">Couldn&apos;t load your feed. Please retry.</p>}
      {status === 'success' && items.length === 0 && <p>Nothing yet. Try searching or uploading.</p>}

      <ul style={{ listStyle: 'none', padding: 0, display: 'grid', gap: '0.5rem' }}>
        {items.map((item) => (
          <li key={item.media_id} style={{ border: '1px solid var(--border)', borderRadius: 8, padding: '0.75rem' }}>
            <a href={`/media/${item.media_id}`}>{item.title}</a>
            <div style={{ color: 'var(--muted)', fontSize: '0.85rem' }}>{item.reasons.join(' · ')}</div>
          </li>
        ))}
      </ul>
    </section>
  );
}
