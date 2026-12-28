'use client';

import { Comments } from '@/components/Comments';
import { EngagementBar } from '@/components/EngagementBar';
import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { DevotionalDetail, ScriptureRef, Category } from '@/lib/types';

export default function DevotionalPage({ params }: { params: Promise<{ id: string }> }) {
  const [devotional, setDevotional] = useState<DevotionalDetail | null>(null);
  const [error, setError] = useState('');
  const [categories, setCategories] = useState<Category[]>([]);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const { id } = await params;
        const data = await api.devotional(id);
        if (!cancelled) {
          setDevotional(data);
          api.categories('devotional', id).then(setCategories).catch(() => {});
        }
      } catch (e) {
        if (!cancelled) setError(e instanceof Error ? e.message : 'Could not load this devotional.');
      }
    })();
    return () => { cancelled = true; };
  }, [params]);

  if (error) return <div className="state error">{error}</div>;
  if (!devotional) return <div className="state"><div className="spinner" /></div>;

  const scripture = (s: ScriptureRef, i: number) => (
    <div className="card" key={`${s.label}-${i}`} style={{ marginTop: 8, background: 'var(--primary-soft)' }}>
      <div className="row-title">{s.label}</div>
      {s.text && <div className="row-sub">{s.text}</div>}
      <div className="row-sub">{s.translation}{s.context ? ` · ${s.context}` : ''}</div>
    </div>
  );

  return (
    <section>
      <h1 className="page-title">{devotional.title}</h1>
      <p className="page-subtitle">Devotional · themed prayer points with scripture</p>
      <EngagementBar type="devotional" id={devotional.id} initialLikeCount={devotional.like_count ?? 0} initialViewCount={devotional.view_count ?? 0} initialLiked={devotional.liked_by_me ?? false} />
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 14 }}>
        {categories.map((c) => <span key={c.id} className="chip active">{c.name}</span>)}
      </div>
      {devotional.summary && <div className="card">{devotional.summary}</div>}
      {devotional.body && <div className="card" style={{ marginTop: 14, whiteSpace: 'pre-wrap' }}>{devotional.body}</div>}

      <h2 className="section-title">Theme scripture</h2>
      {devotional.theme_scriptures.map(scripture)}

      <h2 className="section-title">Prayer points</h2>
      {devotional.prayer_points.map((point) => (
        <div className="card" key={point.id} style={{ marginBottom: 12 }}>
          <div className="row-title">{point.sequence}. {point.title ?? 'Prayer'}</div>
          <div className="row-sub">{point.body}</div>
          {point.scriptures.map(scripture)}
        </div>
      ))}
      <Comments type="devotional" id={devotional.id} />
    </section>
  );
}
