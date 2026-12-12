import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Light/dark themes built from iOS system semantic colors, with centrally
/// registered tokens. No Figma values are claimed (design/figma-reference.md).
abstract final class AppTheme {
  // iOS system blue — a platform semantic color, not an invented brand value.
  static Color get _seed => CupertinoColors.activeBlue.color;

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    fontFamily: 'Montserrat',
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.light,
    ),
    extensions: const <ThemeExtension<dynamic>>[AppTokens.standard],
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    fontFamily: 'Montserrat',
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    ),
    extensions: const <ThemeExtension<dynamic>>[AppTokens.standard],
  );
}
