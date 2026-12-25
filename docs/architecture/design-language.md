# Product design language (2026-12-18)

This is the canonical description of the Prayvotion visual identity. It applies to
Flutter, the user-facing Next.js web app and shared assets. The three signatures
below make the product recognisable; use them consistently rather than treating
them as one-off screen decorations.

## 1. One-sided rounded overlapping borders

Cards (feed events, music, video, posts, devotionals) use square corners on three
sides and a single large rounded corner — **bottom-left, 80dp**. Cards cascade:
each successive card overlaps the previous by **40pt**, achieved with an
`Align` + `heightFactor` slot (a "stack" effect without a `Stack`). The overlap
reveals the rounded scoop of the card behind, like sheets laid on top of one
another. The same one-sided curve appears on app-bar/header bottoms
(bottom-left 28–80dp).

## 2. Collapsing slivers

Substantive screens use slivers that **shrink with scroll offset** and remain
pinned as an app bar at their minimum extent (never scroll entirely away). The
Now Playing hero is the reference implementation: an expanded 16:9 media surface
(video or album art) collapses to a compact bar that stays as the background of
the back button and playback-mode toggle. Header content opacity/gradient
follows the same `shrinkOffset` so content fades coherently.

## 3. Contextual rounded bottom sheets

Short, contextual tasks use rounded bottom sheets, not new screens: quality
selection, add-to-playlist, the "Up Next" queue peek, filters and track actions.
Sheets have rounded top corners, never grow into oversized multi-step forms
(plan §5.2). A sheet that needs more room hands off to a dedicated route (e.g.
swiping past the queue peek opens the full Now Playing list).

## Now Playing specifics

- **Hero:** 16:9 (YouTube-standard) full-width surface. Songs show album art
  (generated default art with a music monogram when no artwork URL exists);
  videos show the video surface. A full-width gradient overlays the hero from
  top to bottom and fades out as the hero collapses.
- **Artist row:** a small artist profile image (or default initials avatar) with
  a **12dp rounded border** sits immediately left of the media title.
- **Sheet-shaped content:** the Lyrics and Comments tabs are one foreground
  surface with rounded top corners that slides above the fixed hero background;
  it is not a modal sheet and does not dim the hero.
- **Title actions:** add to playlist, like and download sit to the right of the
  title. Downloads are real signed-URL downloads into the local download store.
- **Gestures:** pulling down at scroll offset 0 on either tab **collapses Now
  Playing into the current playlist screen** (`/now-playing/queue`, via a
  shrink/slide/fade collapse animation then route replacement) regardless of
  which screen opened the player — never a dropdown/bottom sheet. The back
  button remains the way to return to the originating screen; the collapsing
  route transition is used for that pop as well.
