# Production monitoring & error tracking (Phase 12)

## Stack
- **Prometheus + Grafana** (`infrastructure/monitoring/`, compose `monitoring` profile).
- **Self-hosted GlitchTip / Sentry-compatible adapter** for error tracking; DSN from
  secrets, never in clients; no secrets/private URLs/PII in events.
- Logs: structured, with `X-Request-Id` correlation across Laravel + Redis jobs +
  workers; no secrets/private object keys in logs.

## Metrics to collect (plan §8.8, §17)
API latency/error · upload success/failure · processing queue age · FFmpeg failure
rate + time · transcription duration/failure · search indexing lag · playback startup
· rebuffer · mode/quality transition time · download failure/resume · storage/egress
· worker CPU/GPU/memory + concurrency limits · queue age/retry/dead-letter.

## Alerts
See `infrastructure/monitoring/alerts.yml`. Route critical alerts to on-call;
warning to the team. Alert on stuck jobs, repeated failures, queue growth, storage
exhaustion, API error rate, playback degradation, indexing lag, upload failure.

## Readiness
This is authored configuration; production monitoring is operational only once
Prometheus/Grafana (and error tracking) are deployed and reachable. Verify scrape
targets, alert routing and a test alert on staging.
