import Link from 'next/link';

const NAV = [
  { href: '/', label: 'Home' },
  { href: '/search', label: 'Search' },
  { href: '/library', label: 'Library' },
  { href: '/ministers', label: 'Ministers' },
  { href: '/profile', label: 'Profile' },
];

// Mirrors the mobile five-destination model (plan §5.2); web uses a top nav.
export function AppShell({ children }: { children: React.ReactNode }) {
  return (
    <div style={{ minHeight: '100dvh', display: 'flex', flexDirection: 'column' }}>
      <header
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: '1rem',
          padding: '0.75rem 1rem',
          borderBottom: '1px solid var(--border)',
          flexWrap: 'wrap',
        }}
      >
        <Link href="/" style={{ fontWeight: 700, color: 'var(--foreground)' }}>
          Prayvotion
        </Link>
        <nav style={{ display: 'flex', gap: '1rem', flexWrap: 'wrap' }} aria-label="Primary">
          {NAV.map((item) => (
            <Link key={item.href} href={item.href}>
              {item.label}
            </Link>
          ))}
        </nav>
      </header>
      <main style={{ flex: 1, padding: '1rem', maxWidth: 1100, width: '100%', margin: '0 auto' }}>
        {children}
      </main>
    </div>
  );
}
