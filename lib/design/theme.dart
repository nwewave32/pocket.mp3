import 'package:flutter/material.dart';

import 'tokens.dart';
import 'typography.dart';

/// Build the app theme. Use with `themeMode: ThemeMode.system` so the app
/// follows the device light/dark setting (PRD requirement).
ThemeData buildSoftTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? SoftColors.dark : SoftColors.light;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: c.ground,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      surface: c.ground,
      onSurface: c.text,
      error: c.dangerBottom,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.message,
      contentTextStyle: SoftText.callout(SoftColors.dark).copyWith(color: SoftColors.dark.text),
      actionTextColor: SoftColors.dark.accentText,
    ),
    extensions: <ThemeExtension<dynamic>>[c],
  );
}
