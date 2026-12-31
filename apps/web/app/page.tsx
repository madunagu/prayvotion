'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api, ApiError } from '@/lib/api';
import type { Category, TimelineItem } from '@/lib/types';

type LoadState = 'loading' | 'success' | 'error' | 'offline';

const LABELS: Record<string, string> = {
  media: 'Song / Video',
  event: 'Event',
  post: 'Written post',
  devotional: 'Devotional',
};

function href(item: TimelineItem): string {
  if (item.type === 'post') return `/posts/${item.id}`;
  if (item.type === 'devotional') return `/devotionals/${item.id}`;
  if (item.type === 'event') return `/events/${item.id}`;
  return `/media/${item.id}`;
}

export default function HomePage() {
  const [items, setItems] = useState<TimelineItem[]>([]);
  const [status, setStatus] = useState<LoadState>('loading');
  const [categories, setCategories] = useState<Category[]>([]);
  const [selected, setSelected] = useState<string | null>(null);
  const [error, setError] = useState('');
  const [attempt, setAttempt] = useState(0);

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
  }, [attempt, selected]);

  return (
    <section>
      <h1 className="page-title">Your timeline</h1>
      <p className="page-subtitle">Music, events, written posts and devotionals — one personalised feed.</p>
      <div style={{ display: 'flex', gap: 8, marginBottom: 18 }}>
        <button className="btn ghost" onClick={() => setAttempt((n) => n + 1)}>Refresh</button>
        <Link className="btn primary" href="/search">Find something</Link>
      </div>

      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 18 }}>
        <button className={`chip ${selected === null ? 'active' : ''}`} onClick={() => setSelected(null)}>All</button>
        {categories.map((c) => (
          <button key={c.id} className={`chip ${selected === c.slug ? 'active' : ''}`} onClick={() => setSelected(c.slug)}>{c.name}</button>
        ))}
      </div>

      {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading your timeline…</span></div>}
      {status === 'offline' && <div className="state error" role="alert">You appear to be offline.</div>}
      {status === 'error' && <div className="state error" role="alert">{error}</div>}
      {status === 'success' && items.length === 0 && <div className="state">Nothing yet. Try searching or uploading.</div>}

      <div className="card fade-in" style={{ padding: 0 }}>
        {items.map((item) => (
          <div className="row" key={`${item.type}-${item.id}`}>
            <div className="row-main">
              <div className="row-sub">{LABELS[item.type] ?? item.type} · {item.reasons.join(' · ')}</div>
              <Link href={href(item)} className="row-title">{item.title}</Link>
              {item.excerpt && <div className="row-sub">{item.excerpt}</div>}
              {item.type === 'devotional' && (
                <div className="row-sub">{(item.data.prayer_point_count as number) ?? 0} prayer points</div>
              )}
              {item.type === 'post' && (
                <div className="row-sub">{(item.data.image_count as number) ?? 0} images</div>
              )}
            </div>
            {item.image_url && (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={item.image_url} alt="" style={{ width: 72, height: 72, objectFit: 'cover', borderRadius: 12 }} />
            )}
            <Link className="btn ghost" href={href(item)}>Open</Link>
          </div>
        ))}
      </div>
    </section>
  );
}
