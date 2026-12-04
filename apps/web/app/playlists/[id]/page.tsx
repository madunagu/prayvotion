'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api } from '@/lib/api';
import type { Playlist } from '@/lib/types';

export default function PlaylistDetailPage({ params }: { params: Promise<{ id: string }> }) {
  const [playlist, setPlaylist] = useState<Playlist | null>(null);
  const [status, setStatus] = useState<'loading' | 'success' | 'error'>('loading');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      const { id } = await params;
      try {
        const p = await api.playlist(id);
        if (!cancelled) { setPlaylist(p); setStatus('success'); }
      } catch {
        if (!cancelled) setStatus('error');
      }
    })();
    return () => { cancelled = true; };
  }, [params]);

  if (status === 'loading') return <div className="state"><div className="spinner" /><span>Loading playlist…</span></div>;
  if (status === 'error' || !playlist) return <div className="state error">Could not load this playlist.</div>;

  return (
    <section>
      <Link href="/library" className="row-sub">← Library</Link>
      <h1 className="page-title">{playlist.title}</h1>
      <p className="page-subtitle">{playlist.description || 'No description'} · {playlist.items?.length ?? 0} tracks</p>
      <div className="card fade-in" style={{ padding: 0 }}>
        {(playlist.items ?? []).map((item) => (
          <div className="row" key={item.id}>
            <div className="row-main">
              <Link href={`/media/${item.media_id}`} className="row-title">{item.media_id}</Link>
              <div className="row-sub">track {item.position}</div>
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}
