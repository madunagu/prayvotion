'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { Media, Playlist } from '@/lib/types';

type Tab = 'playlists' | 'liked' | 'history';

export default function LibraryPage() {
  const [tab, setTab] = useState<Tab>('playlists');
  const [playlists, setPlaylists] = useState<Playlist[]>([]);
  const [liked, setLiked] = useState<Media[]>([]);
  const [status, setStatus] = useState<'loading' | 'success' | 'error' | 'offline'>('loading');

  useEffect(() => {
    let cancelled = false;
    const load = async () => {
      try {
        if (tab === 'playlists') setPlaylists(await api.playlists());
        if (tab === 'liked') setLiked(await api.likes());
        if (!cancelled) setStatus('success');
      } catch (error: unknown) {
        if (!cancelled) setStatus((error as { status?: number })?.status === 0 ? 'offline' : 'error');
      }
    };
    load();
    return () => {
      cancelled = true;
    };
  }, [tab]);

  return (
    <section>
      <h1>Library</h1>
      <div role="tablist" style={{ display: 'flex', gap: '0.5rem', marginBottom: '1rem' }}>
        {(['playlists', 'liked', 'history'] as Tab[]).map((t) => (
          <button key={t} role="tab" aria-selected={tab === t} onClick={() => { setStatus('loading'); setTab(t); }}>
            {t === 'playlists' ? 'Playlists' : t === 'liked' ? 'Liked' : 'History'}
          </button>
        ))}
      </div>

      {status === 'loading' && <p>Loading…</p>}
      {status === 'offline' && <p role="alert">You appear to be offline. Cached playlists remain available.</p>}
      {status === 'error' && <p role="alert">Couldn&apos;t load. Please retry.</p>}

      {tab === 'playlists' && (
        <ul style={{ listStyle: 'none', padding: 0 }}>
          {playlists.length === 0 && status === 'success' && <p>No playlists yet.</p>}
          {playlists.map((p) => (
            <li key={p.id} style={{ border: '1px solid var(--border)', borderRadius: 8, padding: '0.75rem', marginBottom: '0.5rem' }}>
              {p.title} <span style={{ color: 'var(--muted)' }}>({p.items?.length ?? 0})</span>
            </li>
          ))}
        </ul>
      )}

      {tab === 'liked' && (
        <ul style={{ listStyle: 'none', padding: 0 }}>
          {liked.length === 0 && status === 'success' && <p>No liked media yet.</p>}
          {liked.map((m) => (
            <li key={m.id} style={{ border: '1px solid var(--border)', borderRadius: 8, padding: '0.75rem', marginBottom: '0.5rem' }}>
              <a href={`/media/${m.id}`}>{m.title}</a>
            </li>
          ))}
        </ul>
      )}

      {tab === 'history' && <p>Listening history appears here. You can clear it anytime from Profile.</p>}
    </section>
  );
}
