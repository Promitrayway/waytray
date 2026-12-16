import 'package:flutter/material.dart';

/// DESIGN_LANGUAGE palette — every colour has one job.
abstract final class Palette {
  static const paper = Color(0xFFF6EEDC);
  static const kraft = Color(0xFFD9B98C);
  static const kraftDeep = Color(0xFFB8925F);
  static const ink = Color(0xFF1F4E4D);
  static const inkSoft = Color(0xFF4F7472);
  static const tomato = Color(0xFFD9483A);
  static const butter = Color(0xFFF2C14E);
  static const night = Color(0xFF25211D);
  static const plum = Color(0xFF7E4B73);
  static const leaf = Color(0xFF4C8A4A);

  /// Offset of the second ink pass (misregistration), in dp.
  static const misregister = Offset(1.5, 1);
}
