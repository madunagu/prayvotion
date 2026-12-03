# ADR-0003: Unified player implementation approach

- Status: proposed (decision required after Phase 1 spike)
- Date: 2026-11-17
- Related: plan.md §3.1, §5.4, §11, Phase 1

## Context
Audio-only and video playback must share one timeline and, where possible, one native
session. `just_audio` does not render video and does not expose every native HLS
track-selection control. A decision cannot be made without device evidence.

## Options
1. `just_audio` adapter for audio + separate `video_player` for video — simple, but
   cannot guarantee a shared session or seamless mode switching.
2. Native unified bridge — Android Media3/ExoPlayer + iOS AVPlayer for both audio and
   video in one native session behind `UnifiedMediaPlayer`. Target architecture.
3. Hybrid — `just_audio` in production for audio-only, native bridge for video.

## Decision
**Pending Phase 1 feasibility spike.** Keep the public Dart API strictly behind the
`UnifiedMediaPlayer` interface so the implementation can change without touching UI
or domain logic. Do not claim gapless transitions until measured on devices.

## Consequences
+ The interface decouples the decision from the rest of the app.
- Device testing is required; not executable in the current environment.

## Test evidence
To be gathered: mode switch at same timestamp, quality change without queue/position
reset, background audio and interruptions on physical iOS/Android.

## Revisit conditions
Phase 1 results, device compatibility of fMP4 vs MPEG-TS HLS, track-selection API
behaviour.
