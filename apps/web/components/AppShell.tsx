'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';

const NAV = [
  { href: '/', label: 'Home', icon: '⌂' },
  { href: '/search', label: 'Search', icon: '⌕' },
  { href: '/library', label: 'Library', icon: '♫' },
  { href: '/ministers', label: 'Ministers', icon: '◌' },
  { href: '/settings', label: 'Settings', icon: '⚙' },
];

export function AppShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  return (
    <div className="app-layout">
      <header className="app-header">
        <Link href="/" className="app-brand">Pray<span>votion</span></Link>
        <div className="header-actions">
          <Link href="/profile" className={pathname === '/profile' ? 'header-link active' : 'header-link'}>Profile</Link>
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
