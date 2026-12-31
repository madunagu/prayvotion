'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { PageTopBar } from '@/components/PageTopBar';
import { api, ApiError } from '@/lib/api';
import type { Media, Playlist } from '@/lib/types';

type Tab = 'playlists' | 'liked' | 'history';
const TABS = [
  { key: 'playlists', label: 'Playlists', icon: '♫' },
  { key: 'liked', label: 'Liked', icon: '♡' },
  { key: 'history', label: 'History', icon: '◷' },
];

export default function LibraryPage() {
  const [tab, setTab] = useState<Tab>('playlists');
  const [playlists, setPlaylists] = useState<Playlist[]>([]);
  const [liked, setLiked] = useState<Media[]>([]);
  const [history, setHistory] = useState<Array<Record<string, unknown>>>([]);
  const [status, setStatus] = useState<'loading' | 'success' | 'error' | 'offline'>('loading');
  const [error, setError] = useState('');
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      setStatus('loading');
      try {
        if (tab === 'playlists') setPlaylists(await api.playlists());
        if (tab === 'liked') setLiked(await api.likes());
        if (tab === 'history') setHistory(await api.history());
        if (!cancelled) setStatus('success');
      } catch (e: unknown) {
        if (cancelled) return;
        setStatus(e instanceof ApiError && e.status === 0 ? 'offline' : 'error');
        setError(e instanceof Error ? e.message : 'Could not load.');
      }
    }
    load();
    return () => { cancelled = true; };
  }, [tab, attempt]);

  return (
    <section className="page-with-topbar">
      <PageTopBar title="Library" subtitle="Your playlists, liked media and listening history." tabs={TABS} activeTab={tab} onTabChange={(k) => setTab(k as Tab)} backHref="/" />
      <div style={{ paddingTop: 8 }}>
        {tab === 'history' && (
          <div style={{ marginBottom: 14 }}>
            <button className="btn ghost" onClick={async () => { await api.clearHistory().catch(() => {}); setAttempt((n) => n + 1); }}>Clear history</button>
          </div>
        )}

        {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading…</span></div>}
        {status === 'offline' && <div className="state error">You appear to be offline.</div>}
        {status === 'error' && <div className="state error">{error}</div>}

        {status === 'success' && tab === 'playlists' && (
          <div className="card fade-in" style={{ padding: 0 }}>
            {playlists.length === 0 && <div className="state">No playlists yet.</div>}
            {playlists.map((p) => (
              <div className="row" key={p.id}>
                <div className="row-main">
                  <Link href={`/playlists/${p.id}`} className="row-title">{p.title}</Link>
                  <div className="row-sub">{p.items?.length ?? 0} tracks · {p.visibility}</div>
                </div>
              </div>
            ))}
          </div>
        )}

        {status === 'success' && tab === 'liked' && (
          <div className="card fade-in" style={{ padding: 0 }}>
            {liked.length === 0 && <div className="state">No liked media yet.</div>}
            {liked.map((m) => (
              <div className="row" key={m.id}>
                <div className="row-main"><Link href={`/media/${m.id}`} className="row-title">{m.title}</Link></div>
                <button className="btn ghost" onClick={async () => { await api.unlike(m.id); setAttempt((n) => n + 1); }}>Unlike</button>
              </div>
            ))}
          </div>
        )}

        {status === 'success' && tab === 'history' && (
          <div className="card fade-in" style={{ padding: 0 }}>
            {history.length === 0 && <div className="state">No listening history yet.</div>}
            {history.map((h, i) => (
              <div className="row" key={String(h.id ?? i)}>
                <div className="row-main">
                  <Link href={`/media/${String(h.media_id)}`} className="row-title">{String(h.media_id)}</Link>
                  <div className="row-sub">played {String(h.played_at ?? '')}</div>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </section>
  );
}
