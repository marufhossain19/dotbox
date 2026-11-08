import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Studio Light Aesthetic
  static const Color background = Color(0xFFF8FAFC); // Slate 50
  static const Color surface = Color(0xFFFFFFFF); // Pure White
  static const Color border = Color(0xFFE2E8F0); // Slate 200
  static const Color textPrimary = Color(0xFF0F172A); // Slate 900
  static const Color textSecondary = Color(0xFF64748B); // Slate 500
  static const Color textMuted = Color(0xFF94A3B8); // Slate 400
  static const Color gridDot = Color(0xFF0F172A); // Slate 900
  static const Color unclaimedLine = Color(0xFFCBD5E1); // Slate 300

  // Player 1 (Sky Blue)
  static const Color p1Primary = Color(0xFF0284C7);
  static const Color p1Fill = Color(0xFFE0F2FE);
  static const Color p1Accent = Color(0xFF38BDF8);

  // Player 2 / AI (Bright Red)
  static const Color p2Primary = Color(0xFFEF4444);
  static const Color p2Fill = Color(0xFFFEE2E2);
  static const Color p2Accent = Color(0xFFF87171);

  // Neutral Accents
  static const Color goldAccent = Color(0xFFF59E0B);
  static const Color amberWarning = Color(0xFFF59E0B);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.light(
        surface: surface,
        primary: textPrimary,
        secondary: p1Primary,
        error: p2Primary,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme().apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
    );
  }
}
