# Incident response runbook (Phase 12)

## Severity
- **SEV1** critical: data exposure, security breach, widespread outage, restore risk.
- **SEV2** major: core feature broken, degraded playback/upload, partial data issue.
- **SEV3** minor: non-critical defect.

## On incident
1. Acknowledge + page on-call; start an incident channel.
2. **Protect users first**: if data may be exposed, pause affected endpoints/feature,
   revoke tokens, stop processing, take down affected media (`POST /admin/media/{id}/takedown`).
3. Gather facts without exposing secrets/private URLs in chats; use correlation IDs.
4. Assess scope (users/media/tenants), impact, duration, root cause.
5. Communicate per policy; preserve evidence; record timeline.
6. Execute recovery (see `backup-restore.md`, `search-rebuild.md`).
7. Postmortem: timeline, root cause, what went well/poorly, action items.

## Security incident extras
Rotate affected secrets/keys; revoke sessions; review audit logs; check no pending
media leaked through public/search/playback; rebuild search indexes if needed;
file a notification if required by law/policy.
