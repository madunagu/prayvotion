import 'package:flutter/material.dart';

/// Central design tokens. Figma values are mapped here only when the approved
/// design file is available (see design/design-tokens.md); no values are invented.
abstract final class AppTheme {
  static const _seed = Color(0xFF5B4CC4);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.light,
    ),
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    ),
  );
}
