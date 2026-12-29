'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api } from '@/lib/api';
import type { MinisterProfile } from '@/lib/types';

export default function MinisterPage({ params }: { params: Promise<{ id: string }> }) {
  const [profile, setProfile] = useState<MinisterProfile | null>(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [following, setFollowing] = useState(false);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const { id } = await params;
        const data = await api.ministerProfile(id);
        if (!cancelled) {
          setProfile(data);
          setFollowing(data.following);
        }
      } catch (e) {
        if (!cancelled) setError(e instanceof Error ? e.message : 'Could not load minister.');
      }
    })();
    return () => { cancelled = true; };
  }, [params]);

  if (error) return <div className="state error">{error}</div>;
  if (!profile) return <div className="state"><div className="spinner" /></div>;

  async function toggleFollow() {
    if (busy) return;
    setBusy(true);
    try {
      if (following) await api.unfollow('artists', profile!.id);
      else await api.follow('artists', profile!.id);
      setFollowing(!following);
    } catch { /* ignore */ } finally { setBusy(false); }
  }

  const label = (p: { role_label?: string | null; role?: string | null }) =>
    (p.role_label ?? '').trim() || (p.role ?? '').trim();

  return (
    <section>
      <Link href="/ministers" className="row-sub">← Ministers</Link>
      <h1 className="page-title">{profile.name}</h1>
      <p className="page-subtitle">
        {profile.counts.media} songs · {profile.counts.events_featured} featured · {profile.counts.church_teams} church teams
      </p>
      {profile.description && <div className="card">{profile.description}</div>}
      {profile.aliases.length > 0 && <p className="row-sub">Also known as: {profile.aliases.join(', ')}</p>}
      <div style={{ margin: '12px 0' }}>
        <button className="btn primary" onClick={toggleFollow} disabled={busy}>
          {following ? 'Following ✓' : 'Follow'}
        </button>
      </div>

      <h2 className="section-title">Songs &amp; videos</h2>
      {profile.media.length === 0 ? (
        <p className="row-sub">No published songs yet.</p>
      ) : (
        <div className="card" style={{ padding: 0 }}>
          {profile.media.map((m) => (
            <div className="row" key={m.id}>
              <div className="row-main">
                <div className="row-title">
                  <Link href={`/media/${m.id}`}>{m.title}</Link>
                </div>
                <div className="row-sub">
                  {[m.media_type, label(m), (m.artists ?? []).map((a) => a.name).join(', ')].filter(Boolean).join(' · ')}
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      <h2 className="section-title">Featured at events</h2>
      {profile.events.length === 0 ? (
        <p className="row-sub">Not featured at any upcoming event yet.</p>
      ) : (
        <div className="card" style={{ padding: 0 }}>
          {profile.events.map((e) => (
            <div className="row" key={e.id}>
              <div className="row-main">
                <div className="row-title"><Link href={`/events/${e.id}`}>{e.name}</Link></div>
                <div className="row-sub">{[label(e), e.starts_at ?? ''].filter(Boolean).join(' · ')}</div>
              </div>
            </div>
          ))}
        </div>
      )}

      <h2 className="section-title">Church teams</h2>
      {profile.organisations.length === 0 ? (
        <p className="row-sub">No church team listed.</p>
      ) : (
        <div className="card" style={{ padding: 0 }}>
          {profile.organisations.map((o) => (
            <div className="row" key={o.id}>
              <div className="row-main">
                <div className="row-title">{o.name}</div>
                <div className="row-sub">{label(o)}</div>
              </div>
            </div>
          ))}
        </div>
      )}
    </section>
  );
}
