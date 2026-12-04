'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { CatalogueEntity } from '@/lib/types';

export default function MinistersPage() {
  const [query, setQuery] = useState('');
  const [items, setItems] = useState<CatalogueEntity[]>([]);
  const [status, setStatus] = useState<'loading' | 'success' | 'error' | 'offline'>('loading');

  useEffect(() => {
    let cancelled = false;
    api
      .catalogue('artists', query || undefined)
      .then((data) => {
        if (!cancelled) { setItems(data); setStatus('success'); }
      })
      .catch((error: unknown) => {
        if (!cancelled) setStatus((error as { status?: number })?.status === 0 ? 'offline' : 'error');
      });
    return () => { cancelled = true; };
  }, [query]);

  return (
    <section>
      <h1>Ministers</h1>
      <p>Discover ministers, worship leaders, singers and artists.</p>
      <input
        value={query}
        onChange={(e) => { setStatus('loading'); setQuery(e.target.value); }}
        placeholder="Search ministers"
        aria-label="Search ministers"
        style={{ width: '100%', maxWidth: 400, padding: '0.5rem', border: '1px solid var(--border)', borderRadius: 8, marginBottom: '1rem' }}
      />
      {status === 'loading' && <p>Loading…</p>}
      {status === 'offline' && <p role="alert">You appear to be offline.</p>}
      {status === 'error' && <p role="alert">Couldn&apos;t load ministers.</p>}
      <ul style={{ listStyle: 'none', padding: 0 }}>
        {items.map((m) => (
          <li key={m.id} style={{ border: '1px solid var(--border)', borderRadius: 8, padding: '0.75rem', marginBottom: '0.5rem' }}>
            {m.name}
          </li>
        ))}
      </ul>
    </section>
  );
}
