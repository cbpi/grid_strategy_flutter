import 'package:flutter/material.dart';

bool appIsNight = false;

abstract final class AppPalette {
  // Ledger paper by day; the same rules remain legible on graphite at night.
  static const lightCanvas = Color(0xFFF6F1E6);
  static const darkCanvas = Color(0xFF0E100F);
  static const lightSurface = Color(0xFFFBF7EF);
  static const darkSurface = Color(0xFF151816);
  static const lightInk = Color(0xFF292720);
  static const darkInk = Color(0xFFECE9E0);
  static const lightMuted = Color(0xFF797367);
  static const darkMuted = Color(0xFF9A9D94);
  static const accent = Color(0xFFE23B22);
  static const sell = Color(0xFFE23B22);
  static const buy = Color(0xFF2E6A4B);

  static ThemeData theme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final canvas = isDark ? darkCanvas : lightCanvas;
    final surface = isDark ? darkSurface : lightSurface;
    final ink = isDark ? darkInk : lightInk;
    const accent = AppPalette.accent;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
        surface: surface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? darkInk : lightInk,
          foregroundColor: isDark ? darkCanvas : lightCanvas,
          shape: const RoundedRectangleBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const RoundedRectangleBorder(),
          side: BorderSide(color: ink.withValues(alpha: .35)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        backgroundColor: canvas,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(),
      ),
      fontFamily: 'sans',
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: ink.withValues(alpha: .10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: const BorderSide(color: accent, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );
  }
}
