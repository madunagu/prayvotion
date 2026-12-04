# Visual validation (plan §5.3.6)

## Reference status
- Figma: none configured; no frame URLs supplied.
- `design/screen.png`: user-supplied image; **this model cannot read images**.
  No measurements, colours or component properties have been extracted or invented.
- Implementation uses iOS system conventions and is documented as such.

## Device/viewport
Physical TECNO KI7 (Android 13, 1080×2232) used for runtime checks; compact phone
and tablet layouts supported. iOS device validation is `[!]` blocked (incomplete
Xcode in this environment).

## Checks performed / to perform
Safe areas (`SafeArea`), 5-tab coexistence with global mini-player, large-title
collapse, text scaling (`TextTheme`), dark mode, empty/error/offline/loading states,
tap targets, swipe-back transitions, reduced motion (`MediaQuery.disableAnimations`).

## Screenshot comparison
Cannot compare against `screen.png` without image reading. Record deviations as
**unresolved — no design frame access**, not as intentional parity. When Figma
access is available: capture device screenshots, compare frames, correct
composition/spacing/typography/crop/safe areas/states, and update this file.
