# Design tokens — Figma variable to Flutter mapping

> Template. Map real Figma variables to Flutter theme tokens only when the design file
> is available. Figma pixel values are inputs; translate them to responsive logical
> Flutter dimensions (plan §5.3.2). Do not scatter raw hex values in widgets.

| Token type | Figma variable | Flutter token | Status |
|---|---|---|---|
| Semantic colour — background | — | `AppColors.background` | pending |
| Semantic colour — surface | — | `AppColors.surface` | pending |
| Accent (primary/secondary) | — | `ColorScheme.primary/secondary` | pending |
| Text / divider / status colours | — | `AppColors.*` | pending |
| Typography — display/section/body/lyrics | — | `AppTextStyles.*` | pending |
| Spacing scale | — | `AppSpacing.*` | pending |
| Corner radii | — | `AppRadii.*` | pending |
| Elevation / shadow | — | `AppElevation.*` | pending |
| Icon sizes / stroke | — | `AppIcons.*` | pending |
| Motion duration / easing | — | `AppMotion.*` | pending |

Implement centrally via `ThemeExtension` + `ColorScheme` + typography. Avoid local
visual exceptions unless documented here with a reason.
