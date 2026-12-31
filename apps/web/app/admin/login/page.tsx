'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { api, setToken } from '@/lib/api';

export default function AdminLoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError('');
    try {
      const res = await api.login(email.trim(), password);
      setToken(res.token);
      const me = await api.me().catch(() => res.user);
      const roles = (me.roles ?? []) as string[];
      if (!roles.includes('admin') && !roles.includes('super_admin')) {
        setToken(null);
        setError('This account does not have admin access.');
        return;
      }
      router.push('/admin/dashboard');
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Login failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="admin-login-page">
      <div className="admin-login-card">
        <div className="admin-brand" style={{ marginBottom: 24 }}>
          <div className="admin-brand-mark">PV</div>
          <div>
            <div className="admin-brand-name" style={{ color: '#fff' }}>Prayvotion</div>
            <div className="admin-brand-sub">Admin Console</div>
          </div>
        </div>
        <h1 className="admin-login-title">Admin sign in</h1>
        <p className="admin-login-sub">Use your administrator account to manage Prayvotion web and mobile.</p>
        <form onSubmit={submit} className="admin-login-form">
          <label className="admin-field">
            <span>Email</span>
            <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoComplete="email" />
          </label>
          <label className="admin-field">
            <span>Password</span>
            <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} required autoComplete="current-password" />
          </label>
          {error && <div className="admin-error">{error}</div>}
          <button className="admin-primary-btn" type="submit" disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
        </form>
        <p className="admin-login-note">Access is enforced server-side. Only admin/super-admin accounts can use admin endpoints.</p>
      </div>
    </div>
  );
}
