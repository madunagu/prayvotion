import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Platform-conventional iOS tokens. Values are derived from the active
/// [ThemeData]/[CupertinoThemeData] and system semantics — no Figma values are
/// claimed (see design/figma-reference.md: screen.png cannot be read by the model).
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.spacingXs,
    required this.spacingSm,
    required this.spacingMd,
    required this.spacingLg,
    required this.cardRadius,
    required this.buttonRadius,
    required this.tileMinHeight,
    required this.fast,
    required this.medium,
    required this.slow,
    required this.curve,
    required this.cardShadow,
  });

  final double spacingXs, spacingSm, spacingMd, spacingLg;
  final double cardRadius, buttonRadius, tileMinHeight;
  final Duration fast, medium, slow;
  final Curve curve;
  final List<BoxShadow> cardShadow;

  static const standard = AppTokens(
    spacingXs: 4,
    spacingSm: 8,
    spacingMd: 16,
    spacingLg: 24,
    cardRadius: 18,
    buttonRadius: 14,
    tileMinHeight: 56,
    fast: Duration(milliseconds: 120),
    medium: Duration(milliseconds: 260),
    slow: Duration(milliseconds: 420),
    curve: Curves.easeInOutCubicEmphasized,
    cardShadow: [
      BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  /// Reduced-motion variant: zero durations, same geometry.
  AppTokens get reducedMotion =>
      copyWith(fast: Duration.zero, medium: Duration.zero, slow: Duration.zero);

  @override
  AppTokens copyWith({
    double? spacingXs,
    double? spacingSm,
    double? spacingMd,
    double? spacingLg,
    double? cardRadius,
    double? buttonRadius,
    double? tileMinHeight,
    Duration? fast,
    Duration? medium,
    Duration? slow,
    Curve? curve,
    List<BoxShadow>? cardShadow,
  }) => AppTokens(
    spacingXs: spacingXs ?? this.spacingXs,
    spacingSm: spacingSm ?? this.spacingSm,
    spacingMd: spacingMd ?? this.spacingMd,
    spacingLg: spacingLg ?? this.spacingLg,
    cardRadius: cardRadius ?? this.cardRadius,
    buttonRadius: buttonRadius ?? this.buttonRadius,
    tileMinHeight: tileMinHeight ?? this.tileMinHeight,
    fast: fast ?? this.fast,
    medium: medium ?? this.medium,
    slow: slow ?? this.slow,
    curve: curve ?? this.curve,
    cardShadow: cardShadow ?? this.cardShadow,
  );

  @override
  AppTokens lerp(AppTokens? other, double t) => this;
}

AppTokens tokens(BuildContext context) =>
    Theme.of(context).extension<AppTokens>() ?? AppTokens.standard;

/// Curated accent palette for timeline cards. The same item always maps to the
/// same colour (stable hash), and the colour is handed to detail screens.
abstract final class AppAccents {
  static const palette = <Color>[
    Color(0xFF6C5CE7),
    Color(0xFFE84D8A),
    Color(0xFF2E9D63),
    Color(0xFF2F80ED),
    Color(0xFFF2994A),
    Color(0xFFEB5757),
    Color(0xFF56CCF2),
    Color(0xFF27AE60),
    Color(0xFF9B51E0),
    Color(0xFFF2C94C),
  ];

  static Color forId(String id) {
    var hash = 2166136261;
    for (final unit in id.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xffffffff;
    }
    return palette[hash % palette.length];
  }

  /// Per-tab colours for the feed (top) tab bar, assigned by tab position.
  /// Lists keep their original order: trending first, then health, then music.
  static const trendingColors = <Color>[
    Color.fromARGB(255, 217, 111, 159),
    Color.fromARGB(255, 133, 65, 176),
    Color.fromARGB(255, 21, 4, 40),
    Color.fromARGB(255, 142, 147, 179),
  ];

  static const healthColors = <Color>[
    Color(0xffB4C55B),
    Color(0xff52912E),
    Color(0xff417623),
    Color(0xff253E12),
  ];

  static const musicColors = <Color>[
    Color(0xff4EBDEF),
    Color(0xff4666E5),
    Color(0xff132641),
  ];

  /// The colour lists, kept nested: each feed tab uses exactly one list.
  static const tabLists = <List<Color>>[
    trendingColors,
    healthColors,
    musicColors,
  ];

  /// Colour for feed tab [index] (0 = first tab/All, 1 = next tab, ...).
  ///
  /// Lists cycle trending -> health -> music -> trending..., and within a
  /// list colours are used in their original order, wrapping when that list
  /// is exhausted: tab0 trending[0], tab1 health[0], tab2 music[0],
  /// tab3 trending[1], tab4 health[1], tab5 music[1], and so on.
  static Color forTabIndex(int index) {
    final list = tabLists[index % tabLists.length];
    final occurrence = index ~/ tabLists.length;
    return list[occurrence % list.length];
  }

  static Color forCard(int tabIndex, int index) {
    final list = tabLists[tabIndex % tabLists.length];
    return list[index % list.length];
  }
}

/// Semantic text styles from the active theme (scales with system text settings).
class AppTextStyles {
  const AppTextStyles._();

  static TextStyle display(BuildContext context) =>
      Theme.of(
        context,
      ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700) ??
      const TextStyle(fontSize: 28, fontWeight: FontWeight.w700);

  static TextStyle title(BuildContext context) =>
      Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600) ??
      const TextStyle(fontSize: 20, fontWeight: FontWeight.w600);

  static TextStyle section(BuildContext context) =>
      Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600) ??
      const TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

  static TextStyle body(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(fontSize: 15);

  static TextStyle metadata(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ) ??
      const TextStyle(fontSize: 12);

  static TextStyle lyric(BuildContext context, {bool active = false}) =>
      Theme.of(context).textTheme.headlineSmall?.copyWith(
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? Theme.of(context).colorScheme.primary : null,
      ) ??
      TextStyle(
        fontSize: 22,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
      );

  static TextStyle button(BuildContext context) =>
      Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600) ??
      const TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
}
