# Design tokens — iOS-conventional implementation mapping

> `plan.md` §5.3 requires the approved Figma file as the visual source of truth.
> In this environment there is **no Figma MCP/frame access** and the model **cannot
> read the supplied `design/screen.png`**. Therefore **no design values are claimed
> from that image**. The tokens below are derived from **iOS system semantics**
> (`ColorScheme.fromSeed(CupertinoColors.activeBlue)`, Material 3 dynamic color,
> `CupertinoTheme`) and centralised in `apps/mobile/lib/app/theme/app_tokens.dart`
> as a `ThemeExtension<AppTokens>`. Replace mappings with real Figma variables when
> frame access is provided; do not scatter raw hex in widgets.

| Token type | Source | Flutter token | Status |
|---|---|---|---|
| Semantic colours (bg/surface/primary/text/divider) | Active `ThemeData.colorScheme` + Cupertino system colors | `Theme.of(context).colorScheme.*` | implemented |
| Display / title / section / body / metadata / lyric | `TextTheme` (scales with system text settings) | `AppTextStyles.*` | implemented |
| Spacing scale (4/8/16/24) | iOS layout convention | `AppTokens.spacingXs/Sm/Md/Lg` | implemented |
| Corner radii (cards 18, buttons 14) | iOS rounded surfaces convention | `AppTokens.cardRadius/buttonRadius` | implemented |
| Min touch target 56dp | iOS 44pt+ convention | `AppTokens.tileMinHeight` | implemented |
| Elevation/shadow (light only) | Subtle card shadow | `AppTokens.cardShadow` | implemented |
| Motion (120/260/420ms, easeInOutCubicEmphasized) | iOS-like spring/curve convention | `AppTokens.fast/medium/slow/curve` | implemented |
| Reduced motion | Platform accessibility | `MediaQuery.disableAnimations` → zero durations | implemented |
| Icons | SF Symbols equivalent | `CupertinoIcons.*` | implemented |

## Dark mode
Driven by `AppTheme.dark` + system `ThemeMode.system`; card shadow disabled in dark.

## Deviations
No Figma parity claim until frames are accessible. All values above are platform
conventions, documented rather than invented from a screenshot.
