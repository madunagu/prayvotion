# Privacy policy (template — requires legal review)

> **Template.** This is a starting point, not legal advice. Have counsel review and
> localise for your jurisdiction before launch. State retention/consent clearly.

- **Data collected**: account identity, uploaded media + extracted/transcript metadata,
  submission + review history, playlists/likes/follows/playback history, downloads,
  privacy-preserving search telemetry, audit logs. Auth secrets are stored securely
  (secure storage; Sanctum tokens; server-side key store) and never logged.
- **Purpose**: provide the service, transcription/search/drafting, moderation, security,
  reliability. No sale of personal data.
- **Sharing**: only as required for the service; no unapproved media exposed.
- **Retention**: define retention for history, rejected content, abandoned drafts,
  audit logs; provide deletion + history-clearing (`DELETE /library/history`,
  `clear history`). Honour takedown/removal requests.
- **Security**: encryption in transit; private buckets; short-lived signed URLs;
  least-privilege; no secrets in logs.
- **Your rights**: access, correction, deletion, export; disable history; manage
  notifications.
