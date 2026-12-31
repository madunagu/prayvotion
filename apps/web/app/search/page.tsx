'use client';

import { useRef, useState } from 'react';
import Link from 'next/link';
import { PageTopBar } from '@/components/PageTopBar';
import { api, ApiError } from '@/lib/api';
import type { SearchResult } from '@/lib/types';

type Scope = 'all' | 'media' | 'lyrics';
const SCOPES = [
  { key: 'all', label: 'All', icon: '✦' },
  { key: 'media', label: 'Songs', icon: '♫' },
  { key: 'lyrics', label: 'Lyrics', icon: '❋' },
];
const RECENTS_KEY = 'prayvotion_recent_searches';

export default function SearchPage() {
  const [query, setQuery] = useState('');
  const [scope, setScope] = useState<Scope>('all');
  const [results, setResults] = useState<SearchResult[]>([]);
  const [status, setStatus] = useState<'idle' | 'loading' | 'success' | 'error' | 'offline'>('idle');
  const [recents, setRecents] = useState<string[]>(() => {
    if (typeof window === 'undefined') return [];
    try { return JSON.parse(window.localStorage.getItem(RECENTS_KEY) ?? '[]'); } catch { return []; }
  });
  const [error, setError] = useState('');
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  function runSearch(q: string, s: Scope) {
    if (q.trim().length < 2) return;
    setStatus('loading');
    setError('');
    api.search(q.trim(), s)
      .then((data) => {
        setResults(data);
        setStatus('success');
        const next = [q.trim(), ...recents.filter((r) => r !== q.trim())].slice(0, 8);
        setRecents(next);
        window.localStorage.setItem(RECENTS_KEY, JSON.stringify(next));
      })
      .catch((e: unknown) => {
        setStatus(e instanceof ApiError && e.status === 0 ? 'offline' : 'error');
        setError(e instanceof Error ? e.message : 'Search failed.');
      });
  }

  function onQueryChange(next: string) {
    setQuery(next);
    if (timer.current) clearTimeout(timer.current);
    if (next.trim().length < 2) { setResults([]); setStatus('idle'); return; }
    timer.current = setTimeout(() => runSearch(next, scope), 300);
  }

  function onScopeChange(next: string) {
    const s = next as Scope;
    setScope(s);
    runSearch(query, s);
  }

  return (
    <section className="page-with-topbar">
      <PageTopBar title="Search" subtitle="Songs, lyrics, ministers and more." tabs={SCOPES} activeTab={scope} onTabChange={onScopeChange} backHref="/" />
      <div style={{ paddingTop: 8 }}>
        <input className="search-input" value={query} onChange={(e) => onQueryChange(e.target.value)} placeholder="Try “worship” or “shepherd”" aria-label="Search" autoComplete="off" />

        {recents.length > 0 && (
          <p className="row-sub" style={{ marginTop: 14 }}>
            Recent: {recents.map((r) => (
              <button key={r} className="chip" style={{ marginRight: 6, marginTop: 6 }} onClick={() => { setQuery(r); runSearch(r, scope); }}>{r}</button>
            ))}
          </p>
        )}

        {status === 'idle' && <div className="state">Type to search.</div>}
        {status === 'loading' && <div className="state"><div className="spinner" /><span>Searching…</span></div>}
        {status === 'offline' && <div className="state error">You appear to be offline. Try again.</div>}
        {status === 'error' && <div className="state error">{error}</div>}
        {status === 'success' && results.length === 0 && <div className="state">No results for “{query}”.</div>}

        {status === 'success' && results.length > 0 && (
          <div className="card fade-in" style={{ padding: 0, marginTop: 16 }}>
            {results.map((r) => (
              <div className="row" key={`${r.kind}-${r.id}`}>
                <div className="row-main">
                  <div className="row-title">
                    {r.kind === 'media' || r.kind === 'lyrics' ? (
                      <Link href={`/media/${r.id}${r.matched_segment?.start_ms ? `?t=${r.matched_segment.start_ms}` : ''}`}>{r.title ?? r.id}</Link>
                    ) : r.kind === 'event' ? (
                      <Link href={`/events/${r.id}`}>{r.title ?? r.id}</Link>
                    ) : (
                      <span>{r.title ?? r.id}</span>
                    )}
                  </div>
                  <div className="row-sub">
                    {r.kind}{r.matched_segment ? ` · ${r.matched_segment.start_ms}ms` : ''}{r.reason ? ` · ${r.reason}` : ''}
                  </div>
                  {r.snippet && <div className="row-sub" style={{ marginTop: 4 }}>{r.snippet}</div>}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </section>
  );
}
