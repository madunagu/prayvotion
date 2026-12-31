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
  if (pathname.startsWith('/admin')) {
    return <>{children}</>;
  }
  return (
    <div className="app-layout">
      <div className="mobile-brand-bar">
        <Link href="/" className="app-brand"><span className="brand-dot" aria-hidden />Pray<span>votion</span></Link>
      </div>
      <div className="app-body">
        <aside className="app-sidebar" aria-label="Primary">
          <div className="sidebar-brand">
            <Link href="/" className="app-brand"><span className="brand-dot" aria-hidden />Pray<span>votion</span></Link>
          </div>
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
          <div className="sidebar-footer">
            <Link href="/profile" className={pathname === '/profile' ? 'side-link active' : 'side-link'}>
              <span className="side-icon" aria-hidden>◍</span>
              <span className="side-label">Profile</span>
            </Link>
          </div>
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
