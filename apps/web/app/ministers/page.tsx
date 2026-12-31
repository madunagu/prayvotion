'use client';

import { useState } from 'react';
import Link from 'next/link';
import { PageTopBar } from '@/components/PageTopBar';
import { api, ApiError } from '@/lib/api';
import type { CatalogueEntity } from '@/lib/types';

const ROLES = [
  { key: 'All', label: 'All', icon: '◌' },
  { key: 'Worship', label: 'Worship', icon: '♫' },
  { key: 'Preaching', label: 'Preaching', icon: '✦' },
  { key: 'Prophetic', label: 'Prophetic', icon: '☼' },
];

export default function MinistersPage() {
  const [query, setQuery] = useState('');
  const [role, setRole] = useState('All');
  const [items, setItems] = useState<CatalogueEntity[]>([]);
  const [status, setStatus] = useState<'idle' | 'loading' | 'success' | 'error' | 'offline'>('idle');
  const [error, setError] = useState('');

  async function load(q: string, r: string) {
    if (q.trim().length < 2 && r === 'All') { setItems([]); setStatus('idle'); return; }
    setStatus('loading');
    const term = r === 'All' ? q : `${r} ${q}`.trim();
    try {
      setItems(await api.catalogue('artists', term));
      setStatus('success');
    } catch (e: unknown) {
      setStatus(e instanceof ApiError && e.status === 0 ? 'offline' : 'error');
      setError(e instanceof Error ? e.message : 'Could not load ministers.');
    }
  }

  return (
    <section className="page-with-topbar">
      <PageTopBar title="Ministers" subtitle="Worship leaders, singers and speakers." tabs={ROLES} activeTab={role} onTabChange={(r) => { setRole(r); void load(query, r); }} backHref="/" />
      <div style={{ paddingTop: 8 }}>
        <input className="search-input" value={query} onChange={(e) => { setQuery(e.target.value); void load(e.target.value, role); }} placeholder="Search ministers" aria-label="Search ministers" />

        {status === 'loading' && <div className="state"><div className="spinner" /><span>Searching…</span></div>}
        {status === 'offline' && <div className="state error">You appear to be offline.</div>}
        {status === 'error' && <div className="state error">{error}</div>}
        {status === 'success' && items.length === 0 && <div className="state">No ministers found.</div>}

        <div className="card fade-in" style={{ padding: 0, marginTop: 16 }}>
          {items.map((m) => (
            <div className="row" key={m.id}>
              <div className="row-main">
                <div className="row-title"><Link href={`/ministers/${m.id}`}>{m.name}</Link></div>
                <div className="row-sub">{(m.aliases ?? []).join(', ')}</div>
              </div>
              <button className="btn ghost" onClick={() => api.follow('artists', m.id).catch(() => {})}>Follow</button>
            </div>
          ))}
        </div>
        <p className="row-sub" style={{ marginTop: 18 }}><Link href="/profile">See followed ministers in your profile →</Link></p>
      </div>
    </section>
  );
}
