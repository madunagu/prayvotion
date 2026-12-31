'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api, ApiError } from '@/lib/api';
import type { Category, TimelineItem } from '@/lib/types';

type LoadState = 'loading' | 'success' | 'error' | 'offline';

const LABELS: Record<string, string> = {
  media: 'Song / Video',
  event: 'Event',
  post: 'Post',
  devotional: 'Devotional',
};

const COLORS = ['#8A56AC', '#5D6FA3', '#7A6A9E', '#4F8A7A', '#A06A7A', '#6B7FB8', '#8A6B5D'];

function href(item: TimelineItem): string {
  if (item.type === 'post') return `/posts/${item.id}`;
  if (item.type === 'devotional') return `/devotionals/${item.id}`;
  if (item.type === 'event') return `/events/${item.id}`;
  return `/media/${item.id}`;
}

function pickColor(id: string, index: number): string {
  let hash = 0;
  for (let i = 0; i < id.length; i++) hash = (hash * 31 + id.charCodeAt(i)) | 0;
  return COLORS[Math.abs(hash + index) % COLORS.length];
}

export default function HomePage() {
  const [items, setItems] = useState<TimelineItem[]>([]);
  const [status, setStatus] = useState<LoadState>('loading');
  const [categories, setCategories] = useState<Category[]>([]);
  const [selected, setSelected] = useState<string | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    async function load() {
      setStatus('loading');
      try {
        const data = await api.timeline(1, 30, selected ?? undefined);
        api.allCategories().then(setCategories).catch(() => {});
        if (cancelled) return;
        setItems(data);
        setStatus('success');
      } catch (e: unknown) {
        if (cancelled) return;
        setStatus(e instanceof ApiError && e.status === 0 ? 'offline' : 'error');
        setError(e instanceof Error ? e.message : 'Could not load your timeline.');
      }
    }
    load();
    return () => { cancelled = true; };
  }, [selected]);

  return (
    <section>
      <p className="row-sub" style={{ fontWeight: 700, letterSpacing: '0.08em', textTransform: 'uppercase', marginBottom: 8 }}>Worship. Word. Community.</p>
      <h1 className="page-title">Your timeline</h1>
      <p className="page-subtitle">Music, videos, events, posts and devotionals — in one feed.</p>

      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 22 }}>
        <button className={`chip ${selected === null ? 'active' : ''}`} onClick={() => setSelected(null)}>All</button>
        {categories.map((c) => (
          <button key={c.id} className={`chip ${selected === c.slug ? 'active' : ''}`} onClick={() => setSelected(c.slug)}>{c.name}</button>
        ))}
      </div>

      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading timeline…</span></div>}
      {status === 'offline' && <div className="state error" role="alert">You appear to be offline. Check your connection and try again.</div>}
      {status === 'error' && <div className="state error" role="alert">{error}</div>}
      {status === 'success' && items.length === 0 && <div className="state">Nothing here yet. Try another category or upload content.</div>}

      {status === 'success' && items.length > 0 && (
        <div className="feed-list">
          {items.map((item, index) => {
            const color = pickColor(item.id, index);
            const image = item.image_url;
            return (
              <Link key={`${item.type}-${item.id}`} href={href(item)} className="feed-card" style={{ background: color }}>
                {image && <div className="bg" style={{ backgroundImage: `url(${image})` }} />}
                <div className="overlay" />
                <div className="content">
                  <div className="eyebrow">{LABELS[item.type] ?? item.type}{item.published_at ? ` · ${new Date(item.published_at).toLocaleDateString()}` : ''}</div>
                  <div className="title">{item.title}</div>
                  {item.excerpt && <div className="meta" style={{ maxWidth: 720 }}>{item.excerpt}</div>}
                  <div className="spacer" />
                  <div className="actions">
                    <span className="pill solid">{item.type === 'media' ? 'Play' : 'Open'}</span>
                    {item.reasons?.slice(0, 2).map((r) => <span key={r} className="pill">{r}</span>)}
                  </div>
                </div>
              </Link>
            );
          })}
        </div>
      )}
    </section>
  );
}
