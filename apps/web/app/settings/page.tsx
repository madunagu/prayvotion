'use client';

import { useState } from 'react';
import Link from 'next/link';
import { PageTopBar } from '@/components/PageTopBar';

export default function SettingsPage() {
  const [dataSaver, setDataSaver] = useState(false);
  const [wifiOnly, setWifiOnly] = useState(false);
  const [autoplay, setAutoplay] = useState(true);
  const [videoPreviews, setVideoPreviews] = useState(false);
  const [quality, setQuality] = useState('auto');

  function save() {
    window.localStorage.setItem('prayvotion_web_settings', JSON.stringify({ dataSaver, wifiOnly, autoplay, videoPreviews, quality }));
  }

  return (
    <section className="page-with-topbar" style={{ maxWidth: 860 }}>
      <PageTopBar title="Settings" subtitle="Playback and data preferences." backHref="/" />
      <div className="card" style={{ marginTop: 8 }}>
        <Toggle label="Data Saver" hint="Prefer audio, low bitrate, no video autoplay" value={dataSaver} onChange={setDataSaver} />
        <Toggle label="Wi-Fi-only downloads" hint="Avoid mobile data for downloads" value={wifiOnly} onChange={setWifiOnly} />
        <Toggle label="Autoplay" hint="Start the next item automatically" value={autoplay} onChange={setAutoplay} />
        <Toggle label="Video previews on mobile data" hint="Disable to save data" value={videoPreviews} onChange={setVideoPreviews} />
        <div className="field" style={{ marginTop: 16 }}>
          <label>Default quality</label>
          <select value={quality} onChange={(e) => setQuality(e.target.value)}>
            <option value="auto">Auto</option>
            <option value="high">High</option>
            <option value="standard">Standard</option>
            <option value="low">Low</option>
            <option value="minimal">Minimal</option>
          </select>
        </div>
        <button className="btn primary" onClick={save} style={{ marginTop: 12 }}>Save preferences</button>
      </div>

      <div className="card" style={{ marginTop: 18 }}>
        <div className="row" style={{ paddingTop: 0 }}>
          <div className="row-main">
            <div className="row-title">Administration</div>
            <div className="row-sub">Review submissions, manage moderation and view audit logs (admin roles only).</div>
          </div>
          <Link className="btn ghost" href="/admin">Open admin panel</Link>
        </div>
      </div>
    </section>
  );
}

function Toggle({ label, hint, value, onChange }: { label: string; hint: string; value: boolean; onChange: (v: boolean) => void }) {
  return (
    <label className="row" style={{ cursor: 'pointer' }}>
      <div className="row-main"><div className="row-title">{label}</div><div className="row-sub">{hint}</div></div>
      <input type="checkbox" checked={value} onChange={(e) => onChange(e.target.checked)} />
    </label>
  );
}
