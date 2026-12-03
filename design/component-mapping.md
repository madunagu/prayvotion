# Figma component → Flutter widget mapping

> Template per plan §5.3.3. Fill in when frames are available; not every Figma layer
> becomes a widget. Prefer a small set of flexible, well-tested components.

| Figma component | Flutter implementation | Status |
|---|---|---|
| Song card variants | `SongCard` (explicit presentation variant) | planned |
| Minister card | `MinisterCard` | planned |
| Playlist card | `PlaylistCard` | planned |
| Event card | `EventCard` | planned |
| Artwork image | `ArtworkImage` (loading/error/fallback) | planned |
| Mini-player | global `MiniPlayer` | planned |
| Lyrics line | `LyricLineTile` / `LyricsView` | planned |
| Search field / filter chip | `AppSearchField` / `SearchFilterChip` | planned |
| Quality selector | `QualitySelectorSheet` | planned |
| Bottom navigation | `AppBottomNavigation` | planned |

Do not paste generated Figma code into production; refactor into project conventions.
