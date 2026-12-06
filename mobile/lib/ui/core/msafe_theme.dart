import 'package:flutter/material.dart';

class MsafeColors {
  static const splashBg = Color(0xFF00172B);
  static const canvasDark = Color(0xFF0D1E28);
  static const sidebarBg = Color(0xFF122734);
  static const surfaceDark = Color(0xFF173242);
  static const surfaceElevated = Color(0xFF1F4154);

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
  static const cyanAccent = Color(0xFF7DD3FC);

  static const presentGreen = Color(0xFF34D399);
  static const absentRed = Color(0xFFF87171);
  static const nonComplianceAmber = Color(0xFFFBBF24);
  static const alertCoral = Color(0xFFFF8A8A);
  static const criticalRed = Color(0xFFE11D48);
  static const tealAccent = Color(0xFF055661);
}

ThemeData buildMsafeTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(
      seedColor: MsafeColors.cardTeal,
      brightness: Brightness.dark,
      primary: MsafeColors.yellow,
      secondary: MsafeColors.cyanAccent,
      surface: MsafeColors.surfaceDark,
    ),
    scaffoldBackgroundColor: MsafeColors.canvasDark,
    cardTheme: CardThemeData(
      color: MsafeColors.surfaceDark,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
    ),
  );
}
