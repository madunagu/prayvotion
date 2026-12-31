'use client';

import { Comments } from '@/components/Comments';
import { EngagementBar } from '@/components/EngagementBar';
import { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import Hls from 'hls.js';
import { api } from '@/lib/api';
import type { Media, PlaybackDescriptor, TranscriptWindow, RenditionDescriptor, Category } from '@/lib/types';

type Props = { params: Promise<{ id: string }>; searchParams: Promise<{ t?: string }> };

export default function MediaPage({ params, searchParams }: Props) {
  const [seekMs, setSeekMs] = useState(0);
  const [id, setId] = useState('');
  const [media, setMedia] = useState<Media | null>(null);
  const [playback, setPlayback] = useState<PlaybackDescriptor | null>(null);
  const [transcript, setTranscript] = useState<TranscriptWindow | null>(null);
  const [categories, setCategories] = useState<Category[]>([]);
  const [status, setStatus] = useState<'loading' | 'success' | 'error'>('loading');
  const [error, setError] = useState('');
  const [quality, setQuality] = useState<'auto' | string>('auto');
  const [mode, setMode] = useState<'audio' | 'video'>('audio');
  const audioRef = useRef<HTMLAudioElement | null>(null);
  const hlsRef = useRef<Hls | null>(null);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      const p = await params;
      if (!cancelled) setId(p.id);
      const q = await searchParams;
      if (cancelled) return;
      setSeekMs(Number(q.t ?? 0) || 0);
      try {
        const [m, pb] = await Promise.all([
          api.media(p.id),
          api.playback(p.id).catch(() => null),
        ]);
        if (cancelled) return;
        setMedia(m);
        setPlayback(pb);
        setStatus('success');
        api.categories('media', p.id).then(setCategories).catch(() => {});
        if (pb) {
          try {
            const tr = await api.transcript(p.id, Number(q.t ?? 0) || 0, (Number(q.t ?? 0) || 0) + 30000);
            if (!cancelled) setTranscript(tr as TranscriptWindow);
          } catch { /* transcript optional */ }
        }
      } catch (e: unknown) {
        if (cancelled) return;
        setStatus('error');
        setError(e instanceof Error ? e.message : 'Could not load this media.');
      }
    })();
    return () => { cancelled = true; };
  }, [params, searchParams]);

  // Attach HLS to the audio element; switch rendition by changing the URL.
  useEffect(() => {
    const audio = audioRef.current;
    const url = playback?.manifest.url;
    if (!audio || !url) return;
    if (hlsRef.current) { hlsRef.current.destroy(); hlsRef.current = null; }
    if (url.endsWith('.m3u8') && Hls.isSupported()) {
      const hls = new Hls();
      hls.loadSource(url);
      hls.attachMedia(audio);
      hlsRef.current = hls;
    } else {
      audio.src = url;
    }
    if (seekMs > 0) audio.currentTime = seekMs / 1000;
    return () => { hlsRef.current?.destroy(); hlsRef.current = null; };
  }, [playback?.manifest.url, seekMs]);

  if (status === 'loading') return <div className="state"><div className="spinner" /><span>Loading…</span></div>;
  if (status === 'error') return <div className="state error" role="alert">{error}</div>;
  if (!media) return null;

  const audioRenditions = playback?.audio_renditions ?? [];
  const videoRenditions = playback?.video_renditions ?? [];
  async function addToPlaylist(mediaId: string) {
    try {
      const playlists = await api.playlists();
      const first = playlists[0];
      if (first) {
        await api.addPlaylistItem(first.id, mediaId);
        return;
      }
      const name = window.prompt('New playlist name');
      if (name) await api.createPlaylist(name);
    } catch { /* ignore */ }
  }

  const rendition: RenditionDescriptor | undefined =
    quality === 'auto' ? undefined : [...audioRenditions, ...videoRenditions].find((r) => r.id === quality);

  const artistLine = (media.artist_names ?? media.artists?.map((a) => a.name) ?? []).join(', ') || 'Unknown artist';
  const art = String((media as { thumbnail_url?: string; image_url?: string }).thumbnail_url || (media as { thumbnail_url?: string; image_url?: string }).image_url || '');
  return (
    <section>
      <div className="hero" style={{ background: 'linear-gradient(135deg, #8A56AC, #352641)' }}>
        {art && <div className="bg" style={{ backgroundImage: `url(${art})` }} />}
        <div className="overlay" />
        <div className="content">
          <Link href="/" className="pill" style={{ width: 'fit-content', marginBottom: 16 }}>← Back</Link>
          <div className="eyebrow" style={{ color: 'rgba(255,255,255,0.8)', fontWeight:700, textTransform:'uppercase', fontSize:12, letterSpacing:'0.06em' }}>{media.media_type}</div>
          <h1 className="title">{media.title}</h1>
          <p style={{ margin: 0, opacity: 0.9 }}>{artistLine}</p>
        </div>
      </div>

      <EngagementBar
        type="media"
        id={media.id}
        initialLikeCount={media.like_count ?? 0}
        initialViewCount={media.view_count ?? 0}
        initialLiked={media.liked_by_me ?? false}
      />

      <div className="grid-2">
        <div className="card">
          <div className="row" style={{ paddingTop: 0 }}>
            <div className="row-main">
              <div className="row-title">Now Playing</div>
              <div className="row-sub">{media.duration_ms ? `${Math.round(media.duration_ms / 1000)}s` : '—'} · package v{playback?.package_version ?? '—'}</div>
            </div>
          </div>
          <audio ref={audioRef} controls preload="metadata" style={{ width: '100%', marginTop: 12 }} />
          {rendition && <p className="row-sub" style={{ marginTop: 10 }}>Selected rendition: {rendition.id} · {rendition.bitrate ?? '—'} bps</p>}
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 14 }}>
            <button className={`chip ${mode === 'audio' ? 'active' : ''}`} onClick={() => setMode('audio')}>Audio</button>
            <button className={`chip ${mode === 'video' ? 'active' : ''}`} onClick={() => setMode('video')} disabled={!playback?.available_modes.includes('video')}>Video</button>
            <select value={quality} onChange={(e) => setQuality(e.target.value)} aria-label="Quality" className="chip">
              <option value="auto">Auto quality</option>
              {[...audioRenditions, ...videoRenditions].map((r) => (
                <option key={r.id} value={r.id}>{r.id}{r.bitrate ? ` (${Math.round(r.bitrate / 1000)}k)` : ''}</option>
              ))}
            </select>
            <button className="btn ghost" onClick={() => void addToPlaylist(id)}>Add to playlist</button>
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 14 }}>
            {categories.map((c) => <span key={c.id} className="chip active">{c.name}</span>)}
          </div>
        </div>

        <div className="card">
          <h2 className="section-title" style={{ marginTop: 0 }}>People on this track</h2>
          {(media.artists ?? []).length === 0 && <p className="row-sub">No credited people yet.</p>}
          {(media.artists ?? []).map((person) => (
            <div className="row" key={person.id}>
              <div className="row-main">
                <div className="row-title"><Link href={`/ministers/${person.id}`}>{person.name}</Link></div>
                <div className="row-sub">{person.role_label ?? person.role ?? ''}</div>
              </div>
              <Link href={`/ministers/${person.id}`} className="row-sub">View</Link>
            </div>
          ))}
        </div>
      </div>

      <h2 className="section-title">Lyrics / Transcript</h2>
      {transcript ? (
        <div className="card fade-in">
          {transcript.is_machine_generated && <p className="row-sub">Machine-generated transcript — not verified lyrics.</p>}
          {transcript.segments.length === 0 && <p className="row-sub">No transcript segments yet.</p>}
          {transcript.segments.map((seg) => (
            <div key={seg.id} className="lyric-line" onClick={() => { if (audioRef.current) audioRef.current.currentTime = seg.start_ms / 1000; }}>
              {seg.text} <span className="row-sub">{formatMs(seg.start_ms)}</span>
            </div>
          ))}
        </div>
      ) : <p className="row-sub">Transcript not available for this media.</p>}
      <Comments type="media" id={id} />
    </section>
  );
}

function formatMs(ms: number): string {
  const total = Math.floor(ms / 1000);
  return `${Math.floor(total / 60)}:${(total % 60).toString().padStart(2, '0')}`;
}
