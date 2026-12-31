'use client';

import { useRouter } from 'next/navigation';

export type PageTab = { key: string; label: string; icon?: string };

export function PageTopBar({
  title,
  subtitle,
  tabs,
  activeTab,
  onTabChange,
  backHref,
}: {
  title: string;
  subtitle?: string;
  tabs?: PageTab[];
  activeTab?: string;
  onTabChange?: (key: string) => void;
  backHref?: string;
}) {
  const router = useRouter();
  return (
    <div className="page-topbar">
      <div className="page-topbar-row">
        <button
          type="button"
          className="page-back-btn"
          aria-label="Go back"
          onClick={() => (backHref ? router.push(backHref) : router.back())}
        >
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2">
            <path strokeLinecap="round" strokeLinejoin="round" d="M15 19l-7-7 7-7" />
          </svg>
        </button>
        <div style={{ minWidth: 0 }}>
          <h1 className="page-topbar-title">{title}</h1>
          {subtitle && <p className="page-topbar-sub">{subtitle}</p>}
        </div>
      </div>
      {tabs && tabs.length > 0 && (
        <div className="page-topbar-tabs" role="tablist" aria-label={`${title} tabs`}>
          {tabs.map((tab) => {
            const active = activeTab === tab.key;
            return (
              <button
                key={tab.key}
                role="tab"
                aria-selected={active}
                className={active ? 'category-tab active' : 'category-tab'}
                onClick={() => onTabChange?.(tab.key)}
              >
                {tab.icon && <span className="category-tab-icon" aria-hidden>{tab.icon}</span>}
                <span className="category-tab-label">{tab.label.toUpperCase()}</span>
              </button>
            );
          })}
        </div>
      )}
    </div>
  );
}
