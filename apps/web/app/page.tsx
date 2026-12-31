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

const TRENDING_COLORS = ['#D96F9F', '#8541B0', '#150428', '#8E93B3'];
const HEALTH_COLORS = ['#B4C55B', '#52912E', '#417623', '#253E12'];
const MUSIC_COLORS = ['#4EBDEF', '#4666E5', '#132641'];
const FEED_COLORS = [...TRENDING_COLORS, ...HEALTH_COLORS, ...MUSIC_COLORS];

function href(item: TimelineItem): string {
  if (item.type === 'post') return `/posts/${item.id}`;
  if (item.type === 'devotional') return `/devotionals/${item.id}`;
  if (item.type === 'event') return `/events/${item.id}`;
  return `/media/${item.id}`;
}

function pickColor(_id: string, index: number): string {
  return FEED_COLORS[index % FEED_COLORS.length];
}

function iconForCategory(name: string): string {
  const n = name.toLowerCase();
  if (n.includes('trend')) return '↗';
  if (n.includes('health')) return '♡';
  if (n.includes('music') || n.includes('worship')) return '♫';
  if (n.includes('well')) return '❋';
  if (n.includes('nutri')) return '◔';
  if (n.includes('fit')) return '〰';
  if (n.includes('communit') || n.includes('family')) return '◌';
  if (n.includes('prayer')) return '☼';
  if (n.includes('word') || n.includes('devot')) return '✦';
  if (n.includes('event')) return '◷';
  return '●';
}

function whenLabel(item: TimelineItem): string {
  if (!item.published_at) return (LABELS[item.type] ?? item.type).toUpperCase();
  const d = new Date(item.published_at);
  return d.toLocaleString(undefined, { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }).toUpperCase();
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

  const tabs: Array<{ key: string | null; label: string; icon: string }> = [
    { key: null, label: 'ALL', icon: '✦' },
    ...categories.map((c) => ({ key: c.slug, label: c.name.toUpperCase(), icon: iconForCategory(c.name) })),
  ];

  return (
    <section className="feed-page">
      <div className="feed-topbar">
        <div className="feed-topbar-inner">
          <div className="category-strip" role="tablist" aria-label="Feed categories">
            {tabs.map((tab) => {
              const active = selected === tab.key;
              return (
                <button
                  key={tab.key ?? '__all__'}
                  role="tab"
                  aria-selected={active}
                  className={active ? 'category-tab active' : 'category-tab'}
                  onClick={() => setSelected(tab.key)}
                >
                  <span className="category-tab-icon" aria-hidden>{tab.icon}</span>
                  <span className="category-tab-label">{tab.label}</span>
                </button>
              );
            })}
          </div>
          <div className="topbar-caret" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2">
              <path strokeLinecap="round" strokeLinejoin="round" d="M19 9l-7 7-7-7" />
            </svg>
          </div>
        </div>
      </div>

      <div className="feed-body">
        {status === 'loading' && <div className="state"><div className="spinner" /><span>Loading timeline…</span></div>}
        {status === 'offline' && <div className="state error" role="alert">You appear to be offline. Check your connection and try again.</div>}
        {status === 'error' && <div className="state error" role="alert">{error}</div>}
        {status === 'success' && items.length === 0 && <div className="state">Nothing here yet. Try another category or upload content.</div>}

        {status === 'success' && items.length > 0 && (
          <div className="feed-list">
            {items.map((item, index) => {
              const color = pickColor(item.id, index);
              const image = item.image_url;
              const badge = LABELS[item.type] ?? item.type;
              const meta = item.excerpt || (item.reasons?.[0] ?? '');
              return (
                <Link key={`${item.type}-${item.id}`} href={href(item)} className="feed-card feed-card-rich" style={{ background: color, zIndex: Math.max(1, 200 - index) }}>
                  {image && <div className="bg" style={{ backgroundImage: `url(${image})` }} />}
                  <div className="overlay" />
                  <svg className="feed-watermark" viewBox="0 0 160 160" fill="none" stroke="currentColor" strokeWidth="4" aria-hidden="true">
                    <circle cx="52" cy="42" r="16" />
                    <path strokeLinecap="round" d="M52 58v54M52 84h20M52 100h14" />
                    <circle cx="118" cy="76" r="14" />
                    <circle cx="96" cy="122" r="14" />
                  </svg>
                  <div className="content">
                    <div>
                      <div className="feed-card-top">
                        <p className="feed-card-time">{whenLabel(item)}</p>
                        <span className="feed-card-badge">{badge}</span>
                      </div>
                      <h2 className="feed-card-title">{item.title}</h2>
                      {meta && <p className="feed-card-excerpt">{meta}</p>}
                    </div>

                    <div className="feed-card-bottom">
                      <div className="feed-card-people">
                        <div className="avatar-stack" aria-hidden="true">
                          <span className="avatar-dot" style={{ background: 'rgba(255,255,255,0.35)' }}>{(item.title || 'P').slice(0, 1).toUpperCase()}</span>
                          <span className="avatar-dot" style={{ background: 'rgba(0,0,0,0.18)' }}>{badge.slice(0, 1).toUpperCase()}</span>
                        </div>
                        <span className="feed-card-people-text">{item.reasons?.slice(0, 2).join(' · ') || `Open ${badge.toLowerCase()}`}</span>
                      </div>
                      <span className="feed-card-cta">{item.type === 'media' ? 'Play' : item.type === 'event' ? 'View' : 'Read'}</span>
                    </div>
                  </div>
                </Link>
              );
            })}
          </div>
        )}
      </div>
    </section>
  );
}
