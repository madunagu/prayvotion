'use client';
import { useMemo, useState } from 'react';

type Option = { id: string; label: string };

export function AdminMultiSelect({ label, options, value, onChange, placeholder }: { label: string; options: Option[]; value: string[]; onChange: (v: string[]) => void; placeholder?: string }) {
  const [q, setQ] = useState('');
  const filtered = useMemo(() => {
    const lower = q.toLowerCase();
    return options.filter((o) => o.label.toLowerCase().includes(lower)).slice(0, 20);
  }, [options, q]);
  const selected = options.filter((o) => value.includes(o.id));
  return (
    <div className="admin-field">
      <span>{label}</span>
      {selected.length > 0 && (
        <div style={{ display:'flex', gap:6, flexWrap:'wrap', marginBottom:6 }}>
          {selected.map((o) => (
            <button type="button" key={o.id} className="chip active" onClick={() => onChange(value.filter((x) => x !== o.id))}>{o.label} ×</button>
          ))}
        </div>
      )}
      <input value={q} onChange={(e) => setQ(e.target.value)} placeholder={placeholder ?? 'Search...'} />
      {q && (
        <div style={{ maxHeight: 180, overflow:'auto', background:'#1A0D25', border:'1px solid rgba(255,255,255,0.1)', borderRadius:12, marginTop:6 }}>
          {filtered.map((o) => {
            const active = value.includes(o.id);
            return <button type="button" key={o.id} style={{ display:'block', width:'100%', textAlign:'left', padding:'10px 12px', background:active?'rgba(139,82,168,0.2)':'transparent', color:'#fff', border:'none', cursor:'pointer' }} onClick={() => onChange(active ? value.filter((x)=>x!==o.id) : [...value, o.id])}>{o.label}</button>;
          })}
          {filtered.length === 0 && <div style={{ padding:10, color:'#9C90A6' }}>No matches</div>}
        </div>
      )}
    </div>
  );
}
