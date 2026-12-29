'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api } from '@/lib/api';
import type { EventDetail } from '@/lib/types';
import { Comments } from '@/components/Comments';
import { EngagementBar } from '@/components/EngagementBar';

export default function EventPage({ params }: { params: Promise<{ id: string }> }) {
  const [event, setEvent] = useState<EventDetail | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const { id } = await params;
        const data = await api.event(id);
        if (!cancelled) setEvent(data);
      } catch (e) {
        if (!cancelled) setError(e instanceof Error ? e.message : 'Could not load event.');
      }
    })();
    return () => { cancelled = true; };
  }, [params]);

  if (error) return <div className="state error">{error}</div>;
  if (!event) return <div className="state"><div className="spinner" /></div>;

  async function toggle() {
    try {
      if (event!.attending) await api.leaveEvent(event!.id);
      else await api.joinEvent(event!.id);
      setEvent(await api.event(event!.id));
    } catch { /* ignore */ }
  }

  return (
    <section>
      <Link href="/" className="row-sub">← Back</Link>
      <h1 className="page-title">{event.name}</h1>
      <p className="page-subtitle">Event · worship, prayer and teaching</p>
      <EngagementBar type="event" id={event.id} initialLikeCount={event.like_count ?? 0} initialViewCount={event.view_count ?? 0} initialLiked={event.liked_by_me ?? false} />
      {event.description && <div className="card">{event.description}</div>}
      <div className="card" style={{ marginTop: 14 }}>
        <div className="row-sub">Starts: {event.starts_at ?? 'TBA'}</div>
        {event.ends_at && <div className="row-sub">Ends: {event.ends_at}</div>}
        <div className="row-sub">{event.attendee_count} attending</div>
        <button className="btn primary" style={{ marginTop: 12 }} onClick={toggle}>
          {event.attending ? 'You are going ✓' : 'Going'}
        </button>
      </div>
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 14 }}>
        {event.categories.map((c) => <span key={c.id} className="chip active">{c.name}</span>)}
      </div>
      {(event.featured ?? event.artists ?? []).length > 0 && (
        <>
          <h2 className="section-title">Featuring</h2>
          <div className="card" style={{ padding: 0, marginBottom: 16 }}>
            {(event.featured ?? event.artists ?? []).map((person) => (
              <div className="row" key={person.id}>
                <div className="row-main">
                  <div className="row-title"><Link href={`/ministers/${person.id}`}>{person.name}</Link></div>
                  <div className="row-sub">{person.role_label ?? person.role ?? ''}</div>
                </div>
              </div>
            ))}
          </div>
        </>
      )}
      <Comments type="event" id={event.id} />
    </section>
  );
}
