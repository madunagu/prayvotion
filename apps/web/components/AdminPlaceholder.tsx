import { AdminShell } from '@/components/AdminShell';

export function AdminPlaceholder({ title, subtitle, items }: { title: string; subtitle?: string; items?: string[] }) {
  return (
    <AdminShell title={title} subtitle={subtitle}>
      <div className="admin-card">
        <h2 className="admin-card-title" style={{ marginBottom: 8 }}>Planned in this section</h2>
        <p className="admin-muted" style={{ marginBottom: 16 }}>This section is mapped in the admin structure. Some parts need backend endpoints/data models before they can be fully live.</p>
        {items && items.length > 0 && (
          <ul style={{ margin: 0, paddingLeft: 18, color: '#E8DDEF', lineHeight: 1.9 }}>
            {items.map((it) => <li key={it}>{it}</li>)}
          </ul>
        )}
      </div>
    </AdminShell>
  );
}
