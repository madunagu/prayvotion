'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { EventDetail } from '@/lib/types';
import { Comments } from '@/components/Comments';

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

  return (
    <section>
      <h1 className="page-title">{event.name}</h1>
      <p className="page-subtitle">Event · worship, prayer and teaching</p>
      {event.description && <div className="card">{event.description}</div>}
      <div className="card" style={{ marginTop: 14 }}>
        <div className="row-sub">Starts: {event.starts_at ?? 'TBA'}</div>
        {event.ends_at && <div className="row-sub">Ends: {event.ends_at}</div>}
      </div>
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 14 }}>
        {event.categories.map((c) => <span key={c.id} className="chip active">{c.name}</span>)}
      </div>
      <Comments type="event" id={event.id} />
    </section>
  );
}
