'use client';

import { useRef, useState } from 'react';
import { api, ApiError } from '@/lib/api';
import type { SearchResult } from '@/lib/types';

type Scope = 'all' | 'media' | 'lyrics';
const SCOPES: Array<{ value: Scope; label: string }> = [
  { value: 'all', label: 'All' },
  { value: 'media', label: 'Songs / Media' },
  { value: 'lyrics', label: 'Lyrics' },
];
const RECENTS_KEY = 'prayvotion_recent_searches';

export default function SearchPage() {
  const [query, setQuery] = useState('');
  const [scope, setScope] = useState<Scope>('all');
  const [results, setResults] = useState<SearchResult[]>([]);
  const [status, setStatus] = useState<'idle' | 'loading' | 'success' | 'error' | 'offline'>('idle');
  const [recents, setRecents] = useState<string[]>(() => {
    if (typeof window === 'undefined') return [];
    try {
      return JSON.parse(window.localStorage.getItem(RECENTS_KEY) ?? '[]');
    } catch {
      return [];
    }
  });
  const [error, setError] = useState('');
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  function runSearch(q: string, s: Scope) {
    if (q.trim().length < 2) return;
    setStatus('loading');
    setError('');
    api
      .search(q.trim(), s)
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
    if (next.trim().length < 2) {
      setResults([]);
      setStatus('idle');
      return;
    }
    // Debounce + cancel obsolete requests; don't send every keystroke (plan §5.6).
    timer.current = setTimeout(() => runSearch(next, scope), 300);
  }

  function onScopeChange(next: Scope) {
    setScope(next);
    runSearch(query, next);
  }

  return (
    <section>
      <h1 className="page-title">Search</h1>
      <p className="page-subtitle">Songs, lyrics, ministers, events and locations. Lyrics matches jump to the exact timestamp.</p>
      <input
        className="search-input"
        value={query}
        onChange={(e) => onQueryChange(e.target.value)}
        placeholder="Try “worship” or “shepherd”"
        aria-label="Search"
        autoComplete="off"
      />
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', margin: '14px 0' }}>
        {SCOPES.map((s) => (
          <button key={s.value} className={`chip ${scope === s.value ? 'active' : ''}`} onClick={() => onScopeChange(s.value)}>
            {s.label}
          </button>
        ))}
      </div>

      {recents.length > 0 && (
        <p className="row-sub">
          Recent: {recents.map((r) => (
            <button key={r} className="chip" style={{ marginRight: 6 }} onClick={() => { setQuery(r); runSearch(r, scope); }}>{r}</button>
          ))}
        </p>
      )}

      {status === 'loading' && <div className="state"><div className="spinner" /><span>Searching…</span></div>}
      {status === 'offline' && <div className="state error" role="alert">You appear to be offline.</div>}
      {status === 'error' && <div className="state error" role="alert">{error || 'Search failed. Please retry.'}</div>}
      {status === 'success' && results.length === 0 && <div className="state">No results. Try a correction or different filters.</div>}

      <div className="card fade-in" style={{ padding: 0 }}>
        {results.map((r, i) => (
          <div className="row" key={`${r.type}:${r.segment_id ?? r.id}:${i}`}>
            <div className="row-main">
              <a href={r.start_ms != null ? `/media/${r.id}?t=${r.start_ms}` : `/media/${r.id}`}>
                {r.title}
                {r.start_ms != null && <span className="row-sub"> · {formatMs(r.start_ms)}</span>}
              </a>
              {r.excerpt && <div className="row-sub">{r.excerpt}</div>}
              <div className="row-sub">match: {r.match_type} · {r.type}</div>
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}

function formatMs(ms: number): string {
  const totalSeconds = Math.floor(ms / 1000);
  const m = Math.floor(totalSeconds / 60);
  const s = totalSeconds % 60;
  return `${m}:${s.toString().padStart(2, '0')}`;
}
