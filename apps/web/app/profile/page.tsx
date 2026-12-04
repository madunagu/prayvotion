'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { api, setToken } from '@/lib/api';
import type { ApiUser } from '@/lib/types';

export default function ProfilePage() {
  const [user, setUser] = useState<ApiUser | null>(null);
  const [status, setStatus] = useState<'loading' | 'success' | 'signed-out'>('loading');
  const [mode, setMode] = useState<'login' | 'register'>('login');
  const [email, setEmail] = useState('dev@example.com');
  const [password, setPassword] = useState('password123');
  const [name, setName] = useState('');
  const [message, setMessage] = useState('');

  useEffect(() => {
    let cancelled = false;
    api.me()
      .then((u) => { if (!cancelled) { setUser(u); setStatus('success'); } })
      .catch(() => { if (!cancelled) setStatus('signed-out'); });
    return () => { cancelled = true; };
  }, []);

  async function submit() {
    setMessage('');
    try {
      const data = mode === 'login'
        ? await api.login(email, password)
        : await api.register(name, email, password, password);
      setToken(data.token);
      setUser(data.user);
      setStatus('success');
    } catch (e) {
      setMessage(e instanceof Error ? e.message : 'Authentication failed.');
    }
  }

  async function logout() {
    try { await api.logout(); } catch { /* ignore */ }
    setToken(null);
    setUser(null);
    setStatus('signed-out');
  }

  if (status === 'loading') return <div className="state"><div className="spinner" /><span>Loading…</span></div>;

  if (status === 'signed-out') {
    return (
      <section style={{ maxWidth: 440, margin: '0 auto' }}>
        <h1 className="page-title">{mode === 'login' ? 'Sign in' : 'Create account'}</h1>
        <p className="page-subtitle">All registered users can upload and build a personal library.</p>
        <div className="card">
          {mode === 'register' && (
            <div className="field"><label>Name</label><input value={name} onChange={(e) => setName(e.target.value)} /></div>
          )}
          <div className="field"><label>Email</label><input type="email" value={email} onChange={(e) => setEmail(e.target.value)} /></div>
          <div className="field"><label>Password</label><input type="password" value={password} onChange={(e) => setPassword(e.target.value)} /></div>
          {message && <p role="alert" style={{ color: 'var(--error)' }}>{message}</p>}
          <button className="btn primary" onClick={submit}>{mode === 'login' ? 'Sign in' : 'Register'}</button>
          <p className="row-sub" style={{ marginTop: 12 }}>
            {mode === 'login' ? 'New here?' : 'Have an account?'}{' '}
            <button className="chip" onClick={() => setMode(mode === 'login' ? 'register' : 'login')}>
              {mode === 'login' ? 'Register' : 'Sign in'}
            </button>
          </p>
        </div>
      </section>
    );
  }

  return (
    <section>
      <h1 className="page-title">{user?.name ?? 'Profile'}</h1>
      <p className="page-subtitle">{user?.email} · roles: {user?.roles?.join(', ') || 'user'}</p>
      <div className="card fade-in" style={{ padding: 0 }}>
        <div className="row"><div className="row-main"><Link href="/uploads" className="row-title">My Uploads</Link><div className="row-sub">Drafts, processing, review status</div></div></div>
        <div className="row"><div className="row-main"><Link href="/library" className="row-title">My Activity</Link><div className="row-sub">Playlists, likes, downloads, history</div></div></div>
        <div className="row"><div className="row-main"><Link href="/settings" className="row-title">Preferences & Settings</Link><div className="row-sub">Data saver, playback, privacy</div></div></div>
        <div className="row"><div className="row-main"><button className="btn ghost" onClick={logout}>Sign out</button></div></div>
      </div>
    </section>
  );
}
