# ADR-0001: Monorepo for API, mobile and workers

- Status: accepted
- Date: 2026-11-17
- Related: plan.md §4.2

## Context
The platform spans a Laravel API, a Flutter app, media/transcription workers and
infrastructure. We need a layout that keeps domain boundaries explicit while allowing
shared contracts and coordinated changes.

## Options
1. Monorepo — all components in one repository.
2. Separate repositories — one per component with a versioned shared API spec.

## Decision
Start with a **monorepo** (`apps/`, `services/`, `infrastructure/`, `docs/`, `design/`).
If the team later splits repositories, preserve the same domain boundaries and move
API contracts into a versioned shared specification.

## Consequences
+ Single clone, coordinated CI, straightforward local compose stack.
+ Design docs, ADRs and API contracts live next to implementations.
- Requires discipline to avoid cross-component coupling; enforce via code review.

## Test evidence
Layout matches plan.md §4.2; no runtime dependency.

## Revisit conditions
Team topology or independent release cadence requiring separate repositories.
