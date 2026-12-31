'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useState } from 'react';

const NAV = [
  { href: '/', label: 'Home', icon: '⌂' },
  { href: '/search', label: 'Search', icon: '⌕' },
  { href: '/library', label: 'Library', icon: '♫' },
  { href: '/ministers', label: 'Ministers', icon: '◌' },
  { href: '/settings', label: 'Settings', icon: '⚙' },
];

export function AppShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const [q, setQ] = useState('');

  function onSearch(e: React.FormEvent) {
    e.preventDefault();
    const query = q.trim();
    if (query) router.push(`/search?q=${encodeURIComponent(query)}`);
    else router.push('/search');
  }

  return (
    <div className="app-layout">
      <header className="topbar">
        <div className="topbar-inner">
          <div className="topbar-row">
            <div className="topbar-brand-wrap">
              <Link href="/" className="app-brand"><span className="brand-dot" aria-hidden />Pray<span>votion</span></Link>
              <span className="brand-badge">Worship &amp; Word</span>
            </div>

            <div className="topbar-right">
              <form className="topbar-search" onSubmit={onSearch} role="search">
                <svg className="topbar-search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
                  <path strokeLinecap="round" strokeLinejoin="round" d="M21 21l-4.35-4.35M17 11A6 6 0 115 11a6 6 0 0112 0z" />
                </svg>
                <input
                  value={q}
                  onChange={(e) => setQ(e.target.value)}
                  type="search"
                  placeholder="Search songs, ministers, lyrics..."
                  aria-label="Search"
                />
              </form>
              <Link href="/profile" className={pathname === '/profile' ? 'topbar-pill active' : 'topbar-pill'}>Profile</Link>
            </div>
          </div>

          <div className="topbar-tabs" role="tablist" aria-label="Main sections">
            {NAV.map((item) => {
              const active = item.href === '/' ? pathname === '/' : pathname.startsWith(item.href);
              return (
                <Link key={item.href} href={item.href} role="tab" aria-selected={active} className={active ? 'topbar-tab active' : 'topbar-tab'}>
                  <span className="topbar-tab-icon" aria-hidden>{item.icon}</span>
                  <span className="topbar-tab-label">{item.label}</span>
                </Link>
              );
            })}
          </div>
          <div className="topbar-caret" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2">
              <path strokeLinecap="round" strokeLinejoin="round" d="M19 9l-7 7-7-7" />
            </svg>
          </div>
        </div>
      </header>

      <div className="app-body">
        <aside className="app-sidebar" aria-label="Primary">
          <nav className="sidebar-nav">
            {NAV.map((item) => {
              const active = item.href === '/' ? pathname === '/' : pathname.startsWith(item.href);
              return (
                <Link key={item.href} href={item.href} className={active ? 'side-link active' : 'side-link'}>
                  <span className="side-icon" aria-hidden>{item.icon}</span>
                  <span className="side-label">{item.label}</span>
                </Link>
              );
            })}
          </nav>
        </aside>
        <main className="app-main fade-in">{children}</main>
      </div>

      <nav className="mobile-bottom-nav" aria-label="Primary">
        {NAV.map((item) => {
          const active = item.href === '/' ? pathname === '/' : pathname.startsWith(item.href);
          return (
            <Link key={item.href} href={item.href} className={active ? 'mobile-nav-item active' : 'mobile-nav-item'}>
              <span className="side-icon" aria-hidden>{item.icon}</span>
              <span className="side-label">{item.label}</span>
            </Link>
          );
        })}
      </nav>
    </div>
  );
}
