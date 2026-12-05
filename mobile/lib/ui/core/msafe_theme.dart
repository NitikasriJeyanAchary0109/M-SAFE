import 'package:flutter/material.dart';

class MsafeColors {
  static const splashBg = Color(0xFF00172B);
  static const darkTop = Color(0xFF223C49);
  static const darkBottom = Color(0xFF8BB6CA);
  static const lightBg = Color(0xFFB8E3E9);

  static const cardTeal = Color(0xFF4F7C82);
  static const cardTealLight = Color(0xFF7A9BA0);
  static const outerGlass = Color(0xB3FAFAFA);
  static const inputWhite = Color(0xFFFAFAFA);
  static const inputText = Color(0xFF1A2A30);

  static const yellow = Color(0xFFFFC64A);
  static const yellowSoft = Color(0xFFF7C863);

  static const presentGreen = Color(0xFF7BE07B);
  static const absentRed = Color(0xFFD97A7A);
  static const nonComplianceAmber = Color(0xFFF0A53A);
  static const alertCoral = Color(0xFFFF8A8A);
  static const criticalRed = Color(0xFFC93B43);
  static const tealAccent = Color(0xFF055661);
}

ThemeData buildMsafeTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(
      seedColor: MsafeColors.cardTeal,
      primary: MsafeColors.yellow,
      surface: MsafeColors.lightBg,
    ),
    scaffoldBackgroundColor: MsafeColors.darkTop,
  );
}
