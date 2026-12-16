import 'package:flutter/material.dart';

import 'palette.dart';

/// DESIGN_LANGUAGE type scale.
abstract final class TextStyles {
  static const _tab = [FontFeature.tabularFigures()];

  static const display = TextStyle(
      fontFamily: 'BricolageCondensed', fontWeight: FontWeight.w800, fontSize: 48,
      height: 1.0, letterSpacing: -0.5, color: Palette.ink);
  static const title = TextStyle(
      fontFamily: 'BricolageCondensed', fontWeight: FontWeight.w800, fontSize: 30,
      height: 1.05, color: Palette.ink);
  static const heading = TextStyle(
      fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 20, height: 1.2,
      color: Palette.ink);
  static const body = TextStyle(
      fontFamily: 'Bricolage', fontWeight: FontWeight.w400, fontSize: 16, height: 1.4,
      color: Palette.ink);
  static const label = TextStyle(
      fontFamily: 'Bricolage', fontWeight: FontWeight.w600, fontSize: 14, height: 1.2,
      letterSpacing: 0.4, color: Palette.ink);
  static const hud = TextStyle(
      fontFamily: 'BricolageCondensed', fontWeight: FontWeight.w800, fontSize: 26,
      height: 1.0, color: Palette.night, fontFeatures: _tab);
  static const small = TextStyle(
      fontFamily: 'Bricolage', fontWeight: FontWeight.w600, fontSize: 12, height: 1.2,
      color: Palette.ink);

  /// Tabular figures for any style showing changing numbers.
  static TextStyle tabular(TextStyle s) => s.copyWith(fontFeatures: _tab);
}
