# Component → Flutter widget mapping (iOS-conventional)

> No Figma frame access; see `design/figma-reference.md`. These are implementation
> mappings to reusable Flutter widgets using iOS system conventions, **not** claims
> about the supplied `screen.png`.

| Concept (plan §5.3.3 / §5.2) | Flutter implementation | Status |
|---|---|---|
| Screen shell / large title | `CupertinoSliverNavigationBar` + `SafeArea` | implemented |
| Bottom navigation | `CupertinoTabBar` in `AppShell` | implemented |
| Page transition | `CupertinoPage` (swipe-back) via go_router | implemented |
| Song/media row | `AppListRow` with `Hero` artwork | implemented |
| Minister card | `AppListRow` + `CircleAvatar` + role chips | implemented |
| Playlist row | `AppListRow` with item count | implemented |
| Event card | `AppCard` (placeholder content until frames) | implemented |
| Artwork image | `Hero` + `CircleAvatar`/`ClipRRect` with fallback icon | implemented |
| Mini-player | global `MiniPlayer` with linear progress + animated play/pause | implemented |
| Lyrics line | `_LyricLine` + `AnimatedContainer` + `LyricsSync` | implemented |
| Search field / filter | `CupertinoSearchTextField` + `AppSegmentedControl` | implemented |
| Quality selector | `CupertinoActionSheet` from Now Playing | implemented |
| Async states | `AppAsyncState` (loading/empty/error/offline/retry) | implemented |
| Primary action | `AppPrimaryButton` (44pt+ target) | implemented |
| Card/section | `AppCard` / `AppSectionHeader` | implemented |

Not every decorative grouping becomes a widget; native primitives are used where
possible (plan §5.3.3).
