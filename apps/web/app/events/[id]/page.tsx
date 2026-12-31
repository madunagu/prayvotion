'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { api } from '@/lib/api';
import type { EventDetail } from '@/lib/types';
import { Comments } from '@/components/Comments';
import { EngagementBar } from '@/components/EngagementBar';

function fmtDate(iso?: string | null) {
  if (!iso) return 'TBA';
  const d = new Date(iso);
  return d.toLocaleString(undefined, { weekday: 'long', month: 'long', day: 'numeric', year: 'numeric' });
}
function fmtTime(iso?: string | null) {
  if (!iso) return '';
  return new Date(iso).toLocaleString(undefined, { hour: 'numeric', minute: '2-digit' });
}

export default function EventPage({ params }: { params: Promise<{ id: string }> }) {
  const router = useRouter();
  const [event, setEvent] = useState<EventDetail | null>(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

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

  async function toggle() {
    if (!event || busy) return;
    setBusy(true);
    try {
      if (event.attending) await api.leaveEvent(event.id);
      else await api.joinEvent(event.id);
      setEvent(await api.event(event.id));
    } finally { setBusy(false); }
  }

  async function share() {
    const url = typeof window !== 'undefined' ? window.location.href : '';
    try {
      await navigator.clipboard.writeText(url);
      alert('Event link copied.');
    } catch { /* ignore */ }
  }

  if (error) return <div className="state error" style={{ padding: 40 }}>{error}</div>;
  if (!event) return <div className="state"><div className="spinner" /></div>;

  const going = event.attendee_count ?? 0;
  const featured = event.featured ?? event.artists ?? [];
  const place = event.location || event.address || 'Location TBA';
  const mapsUrl = (event.latitude && event.longitude)
    ? `https://www.google.com/maps/search/?api=1&query=${event.latitude},${event.longitude}`
    : (event.address || event.location ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(event.address || event.location || '')}` : null);

  return (
    <div className="event-detail">
      <header className="event-hero">
        <div className="event-hero-inner">
          <div className="event-hero-top">
            <button onClick={() => router.back()} aria-label="Go back" className="event-icon-btn">
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2"><path strokeLinecap="round" strokeLinejoin="round" d="M15 19l-7-7 7-7" /></svg>
            </button>
            <p className="event-breadcrumb">Events / {event.categories[0]?.name ?? 'Community'} / Prayvotion</p>
            <button onClick={share} aria-label="Share event" className="event-icon-btn">
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path strokeLinecap="round" strokeLinejoin="round" d="M4 16v2a2 2 0 002 2h12a2 2 0 002-2v-2M12 3v12m0-12l4 4m-4-4L8 7" /></svg>
            </button>
          </div>
          <div className="event-hero-main">
            <h1 className="event-title">{event.name}</h1>
            <div className="event-hero-meta">
              <div className="avatar-stack" aria-hidden="true">
                <span className="avatar-dot" style={{ background: 'rgba(255,255,255,0.35)' }}>P</span>
                <span className="avatar-dot" style={{ background: 'rgba(0,0,0,0.18)' }}>V</span>
                <span className="avatar-dot" style={{ background: 'rgba(255,255,255,0.22)' }}>✦</span>
              </div>
              <p className="event-spots">{going} {going === 1 ? 'person is' : 'people are'} going{event.starts_at ? ` · ${fmtDate(event.starts_at)}` : ''}</p>
            </div>
          </div>
        </div>
      </header>

      <section className="event-rsvp-band">
        <div className="event-rsvp-inner">
          <div className="event-organizer">
            <div className="event-organizer-avatar">{(event.name || 'E').slice(0, 1).toUpperCase()}</div>
            <div>
              <h2 className="event-organizer-name">{event.categories[0]?.name ? `${event.categories[0].name} Event` : 'Prayvotion Event'}</h2>
              <p className="event-organizer-sub">{place}</p>
            </div>
          </div>

          <div className="event-rsvp-card">
            <div className="event-rsvp-copy">
              <span className="event-rsvp-icon" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path strokeLinecap="round" strokeLinejoin="round" d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z" /></svg>
              </span>
              <div>
                <p className="event-rsvp-title">{event.attending ? 'You are going!' : 'Are you going?'}</p>
                <p className="event-rsvp-note">{event.attending ? 'RSVP confirmed' : 'Tap check to join'}</p>
              </div>
            </div>
            <button className={event.attending ? 'event-check on' : 'event-check'} onClick={toggle} disabled={busy} aria-pressed={event.attending} aria-label="Toggle going status">
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.6"><path strokeLinecap="round" strokeLinejoin="round" d="M5 13l4 4L19 7" /></svg>
            </button>
          </div>
        </div>
      </section>

      <main className="event-body">
        <div className="event-grid">
          <div className="event-main">
            <div className="event-fact">
              <span className="event-fact-icon"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path strokeLinecap="round" strokeLinejoin="round" d="M12 8v4l3 2m6-2a9 9 0 11-18 0 9 9 0 0118 0z" /></svg></span>
              <div>
                <p className="event-fact-title">{fmtDate(event.starts_at)}</p>
                <p className="event-fact-sub">{fmtTime(event.starts_at)}{event.ends_at ? ` - ${fmtTime(event.ends_at)}` : ''}</p>
              </div>
            </div>

            <div className="event-fact">
              <span className="event-fact-icon"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path strokeLinecap="round" strokeLinejoin="round" d="M17.657 16.657L13.414 20.9a2 2 0 01-2.828 0l-4.243-4.243a8 8 0 1111.314 0z" /><path strokeLinecap="round" strokeLinejoin="round" d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" /></svg></span>
              <div>
                <p className="event-fact-title">{place}</p>
                <p className="event-fact-sub">{event.address && event.location && event.address !== event.location ? event.address : 'Open for details and directions'}</p>
              </div>
            </div>

            <div className="event-fact">
              <span className="event-fact-icon"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path strokeLinecap="round" strokeLinejoin="round" d="M17 20h5v-2a4 4 0 00-5-3.87M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a4 4 0 015-3.87M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z" /></svg></span>
              <div>
                <p className="event-fact-title">{going} attending</p>
                <p className="event-fact-sub">Join the community for this event</p>
              </div>
            </div>

            {event.description && (
              <div className="event-description">
                <p>{event.description}</p>
              </div>
            )}

            <EngagementBar type="event" id={event.id} initialLikeCount={event.like_count ?? 0} initialViewCount={event.view_count ?? 0} initialLiked={event.liked_by_me ?? false} />

            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
              {event.categories.map((c) => <span key={c.id} className="chip active">{c.name}</span>)}
            </div>

            {featured.length > 0 && (
              <div className="event-people-block">
                <h2 className="event-section-title">Featuring</h2>
                <div className="card flat" style={{ padding: 0 }}>
                  {featured.map((person) => (
                    <div className="row" key={person.id}>
                      <div className="row-main">
                        <div className="row-title"><Link href={`/ministers/${person.id}`}>{person.name}</Link></div>
                        <div className="row-sub">{person.role_label ?? person.role ?? ''}</div>
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            )}

            <div className="event-chat-block">
              <h2 className="event-section-title">Live Chat / Comments</h2>
              <div className="event-chat-card">
                <Comments type="event" id={event.id} />
              </div>
            </div>
          </div>

          <div className="event-side">
            <div className="event-map-card">
              <div className="event-map-visual">
                {event.image ? (
                  <img src={event.image} alt={event.name} style={{ width:'100%', height:'100%', objectFit:'cover' }} />
                ) : (
                  <div className="event-map-placeholder">
                    <svg viewBox="0 0 600 440" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
                      <rect width="600" height="440" fill="#F2F1E8" />
                      <rect x="42" y="34" width="138" height="92" rx="14" fill="#CBE8BA" />
                      <rect x="330" y="28" width="160" height="96" rx="14" fill="#CBE8BA" />
                      <rect x="355" y="190" width="195" height="106" rx="14" fill="#CBE8BA" />
                      <rect x="65" y="285" width="150" height="105" rx="14" fill="#CBE8BA" />
                      <g stroke="#FFFFFF" strokeWidth="11" strokeLinecap="round">
                        <line x1="0" y1="150" x2="600" y2="175" /><line x1="0" y1="262" x2="600" y2="232" />
                        <line x1="220" y1="0" x2="275" y2="440" /><line x1="315" y1="0" x2="345" y2="440" />
                      </g>
                      <g transform="translate(300, 220)">
                        <ellipse cx="0" cy="24" rx="14" ry="5.5" fill="#22122F" opacity="0.22" />
                        <path d="M0 -28 C-15 -28 -25 -17 -25 -3 C-25 13 0 26 0 26 C0 26 25 13 25 -3 C25 -17 15 -28 0 -28 Z" fill="#8C52A6" stroke="#FFFFFF" strokeWidth="2.5" />
                        <circle cx="0" cy="-4" r="8" fill="#FFFFFF" />
                      </g>
                    </svg>
                  </div>
                )}
                <div className="event-map-badge">
                  <div style={{ minWidth: 0 }}>
                    <p className="event-map-badge-label">Venue</p>
                    <p className="event-map-badge-text">{place}</p>
                  </div>
                  {mapsUrl && <a className="event-map-btn" href={mapsUrl} target="_blank" rel="noreferrer">Get Directions</a>}
                </div>
              </div>
            </div>
          </div>
        </div>
      </main>
    </div>
  );
}
