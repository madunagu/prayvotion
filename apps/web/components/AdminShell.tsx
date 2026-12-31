'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useEffect, useState } from 'react';
import { api, setToken } from '@/lib/api';
import type { ApiUser } from '@/lib/types';

const NAV = [
  { href: '/admin/dashboard', label: 'Activity', icon: '◔' },
  { href: '/admin', label: 'Reviews', icon: '✦' },
  { href: '/admin/reports', label: 'Moderation', icon: '◌' },
  { href: '/admin/audit', label: 'Audit logs', icon: '☰' },
  { href: '/admin/users', label: 'Users', icon: '◍' },
];

export function AdminShell({ children, title, subtitle }: { children: React.ReactNode; title: string; subtitle?: string }) {
  const pathname = usePathname();
  const router = useRouter();
  const [user, setUser] = useState<ApiUser | null>(null);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const me = await api.me();
        if (cancelled) return;
        setUser(me);
      } catch {
        if (!cancelled) router.replace('/admin/login');
        return;
      } finally {
        if (!cancelled) setReady(true);
      }
    })();
    return () => { cancelled = true; };
  }, [router]);

  async function logout() {
    try { await api.logout(); } catch {}
    setToken(null);
    router.push('/admin/login');
  }

  if (!ready) return <div className="admin-loading"><div className="spinner" /></div>;

  return (
    <div className="admin-layout">
      <aside className="admin-sidebar">
        <div className="admin-brand">
          <div className="admin-brand-mark">PV</div>
          <div>
            <div className="admin-brand-name">Prayvotion</div>
            <div className="admin-brand-sub">Admin Console</div>
          </div>
        </div>
        <nav className="admin-nav">
          <p className="admin-nav-label">Overview</p>
          {NAV.map((item) => {
            const active = item.href === '/admin' ? pathname === '/admin' || pathname.startsWith('/admin/reviews') : pathname.startsWith(item.href);
            return (
              <Link key={item.href} href={item.href} className={active ? 'admin-nav-item active' : 'admin-nav-item'}>
                <span className="admin-nav-icon" aria-hidden>{item.icon}</span>
                <span>{item.label}</span>
              </Link>
            );
          })}
        </nav>
        <div className="admin-sidebar-footer">
          <div className="admin-user">
            <div className="admin-user-avatar">{(user?.name || 'A').slice(0, 1).toUpperCase()}</div>
            <div style={{ minWidth: 0 }}>
              <div className="admin-user-name">{user?.name ?? 'Admin'}</div>
              <div className="admin-user-role">{(user?.roles ?? []).join(', ') || 'Administrator'}</div>
            </div>
          </div>
          <button className="admin-logout" onClick={() => void logout()}>Sign out</button>
        </div>
      </aside>
      <div className="admin-main-wrap">
        <header className="admin-header">
          <div>
            <h1 className="admin-title">{title}</h1>
            {subtitle && <p className="admin-subtitle">{subtitle}</p>}
          </div>
          <div className="admin-header-right">
            <Link href="/" className="admin-pill">View site</Link>
          </div>
        </header>
        <main className="admin-content">{children}</main>
      </div>
    </div>
  );
}
