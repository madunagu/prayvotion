# Interaction states & flows (plan §5.3.7)

## Five destinations
Home, Search, Library, Ministers, Profile — independent stacks, state preserved.
Upload is reached only via Profile → My Uploads; Now Playing is a separate root
route; secondary surfaces are nested routes, contextual sheets for short tasks.

## Async states (`AppAsyncState`)
`loading` · `success` (with empty message) · `error` (retry) · `offline` (retry).
Every API-backed screen uses these; skeletons are avoided per plan §5.11.

## Player
- Idle / loading source / buffering / playing / paused / error (retry/fallback) /
  unavailable rendition.
- Lyrics-first Now Playing: active line highlighted + animated; manual scroll
  suspends auto-follow and shows **Back to current lyric**; tap line seeks to start.
- Machine transcript is labelled (`source: transcript`) and never presented as
  verified lyrics.
- Quality sheet maps only to available renditions; Data Saver locks audio/minimal.
- Mini-player shows artwork/title/artist/play-pause + compact progress above tabs.

## Uploads / submissions
Uploading → Processing → Draft ready → Awaiting submission → Pending review →
Needs revision / Approved / Rejected / Processing failed. Revision reason shown;
resubmission does not re-upload. Client never sets approval state.

## Accessibility
Semantic labels on controls; min 44pt targets; status is icon+text, not colour-only;
system text scaling and dark mode respected; reduced motion zeroes animations.
