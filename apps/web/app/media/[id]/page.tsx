'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { Media, PlaybackDescriptor } from '@/lib/types';

export default function MediaPage({ params }: { params: Promise<{ id: string }> }) {
  const [media, setMedia] = useState<Media | null>(null);
  const [playback, setPlayback] = useState<PlaybackDescriptor | null>(null);
  const [status, setStatus] = useState<'loading' | 'success' | 'error' | 'offline' | 'unavailable'>('loading');
  const [seekMs, setSeekMs] = useState(0);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const id = (await params).id;
        const search = new URLSearchParams(window.location.search);
        const t = Number(search.get('t'));
        if (!cancelled && Number.isFinite(t) && t > 0) setSeekMs(t);

        const [m, p] = await Promise.all([
          api.media(id),
          api.playback(id).catch(() => null), // playback may be unavailable
        ]);
        if (cancelled) return;
        setMedia(m);
        setPlayback(p);
        setStatus('success');
      } catch (error: unknown) {
        if (cancelled) return;
        setStatus((error as { status?: number })?.status === 0 ? 'offline' : 'error');
      }
    })();
    return () => { cancelled = true; };
  }, [params]);

  return (
    <section>
      {status === 'loading' && <p>Loading…</p>}
      {status === 'offline' && <p role="alert">You appear to be offline.</p>}
      {status === 'error' && <p role="alert">Couldn&apos;t load this media.</p>}

      {media && (
        <>
          <h1>{media.title}</h1>
          <p style={{ color: 'var(--muted)' }}>{media.artists?.join(', ')} · {media.media_type}</p>
          {media.description && <p>{media.description}</p>}

          {seekMs > 0 && <p style={{ color: 'var(--muted)' }}>Starting at {Math.floor(seekMs / 1000)}s (from a timestamped match).</p>}

          {playback ? (
            <div style={{ border: '1px solid var(--border)', borderRadius: 8, padding: '1rem' }}>
              <p>Modes: {playback.available_modes.join(', ')}</p>
              <p>Duration: {Math.round(playback.duration_ms / 1000)}s · package v{playback.package_version}</p>
              <p style={{ color: 'var(--muted)', fontSize: '0.85rem' }}>
                Short-lived signed manifest; renditions: {playback.audio_renditions.length} audio / {playback.video_renditions.length} video.
              </p>
            </div>
          ) : (
            <p role="alert">No validated playback package is available yet.</p>
          )}
        </>
      )}
    </section>
  );
}
