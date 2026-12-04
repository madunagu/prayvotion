'use client';

import { useEffect, useState } from 'react';
import { api, setToken } from '@/lib/api';
import type { ApiUser } from '@/lib/types';

export default function ProfilePage() {
  const [user, setUser] = useState<ApiUser | null>(null);
  const [status, setStatus] = useState<'loading' | 'signed-in' | 'signed-out' | 'offline'>('loading');

  useEffect(() => {
    api
      .me()
      .then((u) => { setUser(u); setStatus('signed-in'); })
      .catch((error: unknown) => setStatus((error as { status?: number })?.status === 0 ? 'offline' : 'signed-out'));
  }, []);

  async function logout() {
    try { await api.logout(); } catch { /* ignore */ }
    setToken(null);
    setUser(null);
    setStatus('signed-out');
  }

  return (
    <section>
      <h1>Profile</h1>
      {status === 'loading' && <p>Loading…</p>}
      {status === 'offline' && <p role="alert">You appear to be offline.</p>}
      {status === 'signed-out' && <p>You&apos;re not signed in. (Login/register wiring is a later slice; no secrets are stored in source.)</p>}
      {status === 'signed-in' && user && (
        <>
          <p>{user.name} · {user.email}</p>
          <p>Roles: {user.roles.join(', ')}</p>
          <ul style={{ listStyle: 'none', padding: 0 }}>
            <li><a href="/uploads">My Uploads</a></li>
            <li><a href="/library">My Activity</a></li>
          </ul>
          <button onClick={logout}>Sign out</button>
        </>
      )}
    </section>
  );
}
