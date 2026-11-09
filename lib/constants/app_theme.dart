import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/settings_service.dart';

class AppTheme {
  static bool get isDark => SettingsService().isDarkMode;

  static const Color darkBackground = Color(0xFF000000);
  static const Color lightBackground = Color(0xFFF8FAFC);

  // Solid Pure Black Dark vs Studio Light
  static Color get background =>
      isDark ? darkBackground : lightBackground;
  static Color get surface =>
      isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF);
  static Color get border =>
      isDark ? const Color(0xFF262626) : const Color(0xFFE2E8F0);
  static Color get textPrimary =>
      isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  // High-contrast foreground for text/icons rendered on top of textPrimary background
  static Color get onPrimary =>
      isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  static Color get textSecondary =>
      isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);
  static Color get textMuted =>
      isDark ? const Color(0xFF71717A) : const Color(0xFF94A3B8);
  static Color get gridDot =>
      isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0F172A);
  static Color get unclaimedLine =>
      isDark ? const Color(0xFF27272A) : const Color(0xFFCBD5E1);

  // Player 1 (Sky Blue)
  static const Color p1Primary = Color(0xFF0284C7);
  static Color get p1Fill => isDark
      ? const Color(0xFF0C4A6E).withValues(alpha: 0.45)
      : const Color(0xFFE0F2FE);
  static const Color p1Accent = Color(0xFF38BDF8);

  // Player 2 / AI (Bright Red)
  static const Color p2Primary = Color(0xFFEF4444);
  static Color get p2Fill => isDark
      ? const Color(0xFF7F1D1D).withValues(alpha: 0.45)
      : const Color(0xFFFEE2E2);
  static const Color p2Accent = Color(0xFFF87171);

  // Neutral Accents
  static const Color goldAccent = Color(0xFFF59E0B);
  static const Color amberWarning = Color(0xFFF59E0B);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      colorScheme: const ColorScheme.light(
        surface: Color(0xFFFFFFFF),
        primary: Color(0xFF0F172A),
        secondary: p1Primary,
        error: p2Primary,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme().apply(
        bodyColor: const Color(0xFF0F172A),
        displayColor: const Color(0xFF0F172A),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF8FAFC),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Color(0xFF0F172A)),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFFFFFFFF),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF000000),
      colorScheme: const ColorScheme.dark(
        surface: Color(0xFF111111),
        primary: Color(0xFFF8FAFC),
        secondary: p1Primary,
        error: p2Primary,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme().apply(
        bodyColor: const Color(0xFFF8FAFC),
        displayColor: const Color(0xFFF8FAFC),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF000000),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Color(0xFFF8FAFC)),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF111111),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF262626), width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF111111),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF262626), width: 1),
        ),
      ),
    );
  }
}
