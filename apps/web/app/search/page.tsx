'use client';

import { useEffect, useMemo, useRef, useState } from 'react';
import { api } from '@/lib/api';
import type { SearchResult } from '@/lib/types';

type Scope = 'all' | 'media' | 'lyrics';

export default function SearchPage() {
  const [query, setQuery] = useState('');
  const [scope, setScope] = useState<Scope>('all');
  const [results, setResults] = useState<SearchResult[]>([]);
  const [status, setStatus] = useState<'idle' | 'loading' | 'success' | 'error' | 'offline'>('idle');
  const recentsKey = 'prayvotion_recent_searches';

  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const recents = useMemo<string[]>(() => {
    if (typeof window === 'undefined') return [];
    try {
      return JSON.parse(window.localStorage.getItem(recentsKey) ?? '[]');
    } catch {
      return [];
    }
  }, [results]);

  // Debounce + cancel obsolete requests; don't send every keystroke (plan §5.6).
  useEffect(() => {
    if (timer.current) clearTimeout(timer.current);
    if (query.trim().length < 2) {
      setResults([]);
      setStatus('idle');
      return;
    }
    timer.current = setTimeout(() => {
      setStatus('loading');
      api
        .search(query.trim(), scope)
        .then((data) => {
          setResults(data);
          setStatus('success');
          const next = [query.trim(), ...recents.filter((r) => r !== query.trim())].slice(0, 8);
          window.localStorage.setItem(recentsKey, JSON.stringify(next));
        })
        .catch((error) => setStatus(error?.status === 0 ? 'offline' : 'error'));
    }, 300);
    return () => {
      if (timer.current) clearTimeout(timer.current);
    };
  }, [query, scope, recents]);

  return (
    <section>
      <h1>Search</h1>
      <div style={{ display: 'flex', gap: '0.5rem', flexWrap: 'wrap', marginBottom: '1rem' }}>
        <input
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder="Songs, lyrics, ministers, events, locations"
          aria-label="Search"
          style={{ flex: 1, minWidth: 200, padding: '0.5rem', border: '1px solid var(--border)', borderRadius: 8 }}
        />
        <label>
          Scope{' '}
          <select value={scope} onChange={(e) => setScope(e.target.value as Scope)}>
            <option value="all">All</option>
            <option value="media">Songs/Media</option>
            <option value="lyrics">Lyrics</option>
          </select>
        </label>
      </div>

      {status === 'loading' && <p>Searching…</p>}
      {status === 'offline' && <p role="alert">You appear to be offline.</p>}
      {status === 'error' && <p role="alert">Search failed. Please retry.</p>}
      {status === 'success' && results.length === 0 && <p>No results. Try a correction or different filters.</p>}

      <ul style={{ listStyle: 'none', padding: 0, display: 'grid', gap: '0.5rem' }}>
        {results.map((r, i) => (
          <li key={`${r.type}:${r.segment_id ?? r.id}:${i}`} style={{ border: '1px solid var(--border)', borderRadius: 8, padding: '0.75rem' }}>
            <a href={r.start_ms != null ? `/media/${r.id}?t=${r.start_ms}` : `/media/${r.id}`}>
              {r.title}
              {r.start_ms != null && <span style={{ color: 'var(--muted)' }}> · {formatMs(r.start_ms)}</span>}
            </a>
            {r.excerpt && <p style={{ color: 'var(--muted)', margin: '0.25rem 0 0' }}>{r.excerpt}</p>}
            <div style={{ color: 'var(--muted)', fontSize: '0.8rem' }}>match: {r.match_type}</div>
          </li>
        ))}
      </ul>
    </section>
  );
}

function formatMs(ms: number): string {
  const totalSeconds = Math.floor(ms / 1000);
  const m = Math.floor(totalSeconds / 60);
  const s = totalSeconds % 60;
  return `${m}:${s.toString().padStart(2, '0')}`;
}
