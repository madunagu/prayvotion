'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useEffect, useState } from 'react';
import { api, setToken } from '@/lib/api';
import type { ApiUser } from '@/lib/types';

const GROUPS = [
  { label: 'Overview', items: [
    { href: '/admin/dashboard', label: 'Dashboard', icon: '◔' },
    { href: '/admin', label: 'Review Queue', icon: '✓' },
  ]},
  { label: 'Content & Feed', items: [
    { href: '/admin/content/posts', label: 'Posts', icon: '▤' },
    { href: '/admin/content/devotionals', label: 'Devotionals', icon: '✦' },
    { href: '/admin/content/comments', label: 'Comments & Chat', icon: '◌' },
    { href: '/admin/content/featured', label: 'Featured / Pinned', icon: '★' },
  ]},
  { label: 'Music & Media', items: [
    { href: '/admin/media/tracks', label: 'Tracks', icon: '♫' },
    { href: '/admin/media/albums', label: 'Albums / Singles', icon: '▣' },
    { href: '/admin/media/playlists', label: 'Playlists', icon: '≡' },
    { href: '/admin/media/artists', label: 'Artists & Creators', icon: '◍' },
  ]},
  { label: 'Events & Meetups', items: [
    { href: '/admin/events', label: 'All Events', icon: '◷' },
    { href: '/admin/events/builder', label: 'Event Builder', icon: '✎' },
    { href: '/admin/events/rsvps', label: 'RSVPs & Check-In', icon: '☑' },
    { href: '/admin/events/chat', label: 'Event Live Chat', icon: '◌' },
  ]},
  { label: 'Users & Community', items: [
    { href: '/admin/users', label: 'User Directory', icon: '◍' },
    { href: '/admin/churches', label: 'Churches', icon: '⌂' },
    { href: '/admin/community/groups', label: 'Groups & Communities', icon: '◎' },
    { href: '/admin/reports', label: 'Reports & Appeals', icon: '⚑' },
  ]},
  { label: 'Analytics & Insights', items: [
    { href: '/admin/analytics/streaming', label: 'Streaming Metrics', icon: '↗' },
    { href: '/admin/analytics/events', label: 'Event Conversion', icon: '◷' },
    { href: '/admin/analytics/social', label: 'Social Engagement', icon: '♡' },
  ]},
  { label: 'Monetization', items: [
    { href: '/admin/monetization/orders', label: 'Orders & Tickets', icon: '₦' },
    { href: '/admin/monetization/payouts', label: 'Payouts & Refunds', icon: '⇄' },
    { href: '/admin/monetization/promos', label: 'Promos & Subscriptions', icon: '%' },
  ]},
  { label: 'System & Settings', items: [
    { href: '/admin/settings/roles', label: 'Roles & Permissions', icon: '⚙' },
    { href: '/admin/settings/categories', label: 'Categories & Tags', icon: '▦' },
    { href: '/admin/settings/notifications', label: 'Push & Broadcasts', icon: '◉' },
    { href: '/admin/settings/health', label: 'API / Storage / Health', icon: '⎈' },
    { href: '/admin/audit', label: 'Audit Logs', icon: '☰' },
  ]},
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
          {GROUPS.map((group) => (
            <div key={group.label} className="admin-nav-group">
              <p className="admin-nav-label">{group.label}</p>
              {group.items.map((item) => {
                const active = item.href === '/admin'
                  ? (pathname === '/admin' || pathname.startsWith('/admin/reviews'))
                  : (pathname === item.href || (item.href !== '/admin/dashboard' && pathname.startsWith(item.href)));
                return (
                  <Link key={item.href} href={item.href} className={active ? 'admin-nav-item active' : 'admin-nav-item'}>
                    <span className="admin-nav-icon" aria-hidden>{item.icon}</span>
                    <span>{item.label}</span>
                  </Link>
                );
              })}
            </div>
          ))}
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
