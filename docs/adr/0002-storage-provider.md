# ADR-0002: S3-compatible private object storage provider

- Status: proposed
- Date: 2026-11-17
- Related: plan.md §3, §11

## Context
Originals and renditions must be private, opaque-keyed and delivered via signed URLs
with byte-range support. We need an S3-compatible target for local/staging/production.

## Options
1. MinIO — mature, widely used; licence model requires review before production.
2. Garage — open-source, lightweight, self-hosted S3-compatible.
3. SeaweedFS — open-source, scalable; more operational complexity.

## Decision
Use an **S3-compatible abstraction**. Local compose uses MinIO for developer
familiarity **only after licence review**; evaluate Garage/SeaweedFS as the default
self-hosted target per the plan. Application code depends on an S3 client interface,
not a vendor SDK, so the provider is swappable.

## Consequences
+ Provider can be changed without touching domain logic.
- Signed URL / multipart / ETag behaviour differs by provider; validate nested HLS
  signed delivery on both mobile platforms before committing (plan §11).

## Test evidence
None yet — provider licence review and signed-delivery validation pending.

## Revisit conditions
Licence review outcome, nested HLS delivery test results, operational cost.
