'use client';

import { useState } from 'react';

export default function SettingsPage() {
  const [dataSaver, setDataSaver] = useState(false);
  const [wifiOnly, setWifiOnly] = useState(false);
  const [autoplay, setAutoplay] = useState(true);
  const [videoPreviews, setVideoPreviews] = useState(false);
  const [quality, setQuality] = useState('auto');

  function save() {
    window.localStorage.setItem('prayvotion_web_settings', JSON.stringify({
      dataSaver, wifiOnly, autoplay, videoPreviews, quality,
    }));
  }

  return (
    <section style={{ maxWidth: 640 }}>
      <h1 className="page-title">Settings</h1>
      <p className="page-subtitle">Stored locally; auth credentials are managed by the server, never here.</p>
      <div className="card">
        <Toggle label="Data Saver" hint="Prefer audio, low bitrate, no video autoplay" value={dataSaver} onChange={(v) => { setDataSaver(v); }} />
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
