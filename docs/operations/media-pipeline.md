# Media processing & transcription runbook (Phase 5)

## Scope
Laravel coordinates; long-running work runs in isolated workers. No transcoding or
transcription happens in a web request. Processing state is separate from editorial
state. Every stage is idempotent and independently retryable.

## Stages (`media_processing_stages`)
`probe` → {`thumbnail`, `audio_extraction`, `audio_renditions`, `video_renditions`,
`hls_packaging`, `metadata_extraction`, `transcription`}

Per-stage state: `queued`, `running`, `succeeded`, `retryable_failed`,
`permanent_failed`, `cancelled`; plus attempt count, worker version, correlation ID,
error category/detail. Re-running a succeeded stage is a no-op (idempotency key).

## Workers / infrastructure required
- **FFmpeg worker** (separate queue, bounded concurrency, CPU/memory limits): ffprobe
  inspection, thumbnails, normalized 16 kHz mono transcription audio, audio/video
  renditions, HLS packaging with a shared timeline.
- **Transcription worker** (separate queue, optionally GPU): faster-whisper behind
  `Transcriber`; benchmark whisper.cpp as alternative.
- **Redis/Horizon** for queue orchestration. Correlation IDs span Laravel, jobs and
  workers.

## Invariants
- Originals are immutable and private; `media` stores no playback URL.
- Renditions never upscale the source; only source-appropriate profiles are generated
  (`RenditionPlanner`).
- HLS variants must share a canonical timeline; `HlsManifestValidator` rejects
  mismatches, duplicate segments and empty packages before marking a package ready.
- A failed transcription never invalidates successful encoding; a failed rendition
  never discards other successful outputs.
- Long recordings are split with overlap (`ChunkPlanner`); chunk-relative segment
  times are translated back to canonical milliseconds and deduplicated
  (`ChunkResultMerger`). Raw machine output is an immutable transcript version;
  corrections create a new version and never overwrite it (`TranscriptVersioner`).
- Machine transcripts are labelled as such in the API (`is_machine_generated`) — they
  are not verified lyrics.

## Operations
- `php artisan media:reprocess {media}` — queue reprocessing with a **new** package
  version; the currently published version stays live until the replacement validates.
- `php artisan uploads:cleanup` — abort expired multipart sessions (never touches
  completed originals).
- Transcript retrieval: `GET /api/v1/media/{media}/transcript?from_ms=&to_ms=&limit=`
  returns only a bounded segment window around playback position.

## Benchmarks still required (not run here)
Representative corpus: Nigerian English accents, Pidgin, selected Nigerian languages,
sermons, prayers, noisy live events, choir recordings, studio songs. Measure WER,
language ID, processing time per audio hour, memory/GPU use, failure rate. Benchmark
fMP4/CMAF vs MPEG-TS HLS with Media3/AVPlayer on target OS versions.

## Environment note
This environment has no ffmpeg/ffprobe, whisper, Redis or S3 runtime, so the adapters
are bound to deterministic fakes and all logic is covered by unit/feature tests.
Production must replace `FfprobeInspector`, `Transcriber` and the storage adapter with
real workers before launch.
