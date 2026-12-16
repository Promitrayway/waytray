import 'package:flutter/material.dart';

import 'palette.dart';
import 'text_styles.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.ink,
    brightness: Brightness.light,
  ).copyWith(
    primary: Palette.tomato,
    onPrimary: Palette.paper,
    secondary: Palette.ink,
    onSecondary: Palette.paper,
    surface: Palette.paper,
    onSurface: Palette.ink,
    error: Palette.plum,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.paper,
    fontFamily: 'Bricolage',
    textTheme: const TextTheme(
      displayLarge: TextStyles.display,
      titleLarge: TextStyles.title,
      titleMedium: TextStyles.heading,
      bodyMedium: TextStyles.body,
      labelLarge: TextStyles.label,
      bodySmall: TextStyles.small,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Palette.tomato,
      selectionColor: Color(0x55F2C14E),
    ),
    focusColor: const Color(0x33D9483A),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
