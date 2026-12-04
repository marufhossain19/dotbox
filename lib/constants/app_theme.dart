import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/settings_service.dart';

class PlayerColorOption {
  final String id;
  final String name;
  final Color fill;
  final Color textOnDark;
  final Color textOnLight;

  const PlayerColorOption({
    required this.id,
    required this.name,
    required this.fill,
    required this.textOnDark,
    required this.textOnLight,
  });

  Color textColor(bool isDark) => isDark ? textOnDark : textOnLight;

  Color activeCardBg(bool isDark) => isDark
      ? Color.lerp(const Color(0xFF121212), fill, 0.12)!
      : Color.lerp(const Color(0xFFFFFFFF), fill, 0.10)!;
}

/// Central design system tokens for DotBox (Dark: true black, Light: crisp white).
/// Zero purple/indigo/navy tints; pure neutral greys with Yellow, Blue, and Coral accents.
class AppTheme {
  static bool get isDark => SettingsService().isDarkMode;

  // --- Font Families ---
  static const String displayFont = 'Fredoka';
  static const String bodyFont = 'Inter';

  // --- Core Neutrals (Dark | Light) ---
  static const Color darkBackground = Color(0xFF000000);
  static const Color lightBackground = Color(0xFFFFFFFF);

  static Color get background => isDark ? darkBackground : lightBackground;
  static Color get surface =>
      isDark ? const Color(0xFF121212) : const Color(0xFFF5F5F7);
  static Color get surface2 =>
      isDark ? const Color(0xFF1F1F1F) : const Color(0xFFEDEDF0);
  static Color get selectedCardBg =>
      isDark ? const Color(0xFF1A1A1A) : const Color(0xFFE6F2FF);
  static Color get border =>
      isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE1E1E6);
  static Color get borderStrong =>
      isDark ? const Color(0xFF3F3F44) : const Color(0xFFC7C7CC);
  static Color get gridDots =>
      isDark ? const Color(0xFF55555B) : const Color(0xFFB8B8BF);

  static Color get textPrimary =>
      isDark ? const Color(0xFFFAFAFA) : const Color(0xFF111111);
  static Color get textMuted =>
      isDark ? const Color(0xFFA1A1A6) : const Color(0xFF5F6368);
  static Color get textSecondary =>
      isDark ? const Color(0xFFD1D1D6) : const Color(0xFF3A3A3C);

  static Color get overlay =>
      isDark ? const Color(0xCC000000) : const Color(0x73000000);

  // Backward-compatible aliases used by existing logic
  static Color get gridDot => textPrimary;
  static Color get unclaimedLine => gridDots;
  static Color get onPrimary => inkOnYellow;

  // --- Accents ---
  static const Color primaryYellow = Color(0xFFFFC93C);
  static const Color pressedYellowEdge = Color(0xFFC9951A);
  static const Color inkOnYellow = Color(0xFF111111);

  static const Color playerBlue = Color(0xFF0A84FF);
  static Color get playerBlueText =>
      isDark ? const Color(0xFF5AB0FF) : const Color(0xFF0060D6);

  static const Color aiCoral = Color(0xFFFF5D7A);
  static Color get aiCoralText =>
      isDark ? const Color(0xFFFF8FA3) : const Color(0xFFC72A47);

  static Color get inkOnAccent =>
      isDark ? const Color(0xFF000000) : const Color(0xFF111111);

  // Semantic aliases
  static const Color p1Primary = playerBlue;
  static Color get p1Text => playerBlueText;
  static Color get p1Fill =>
      isDark ? const Color(0xFF1A1A1A) : const Color(0xFFE6F2FF);
  static const Color p1Accent = playerBlue;

  static const Color p2Primary = aiCoral;
  static Color get p2Text => aiCoralText;
  static Color get p2Fill =>
      isDark ? const Color(0xFF261418) : const Color(0xFFFFECEF);
  static const Color p2Accent = aiCoral;

  static const Color goldAccent = primaryYellow;
  static const Color amberWarning = primaryYellow;
  static const Color errorColor = aiCoral;
  static const Color successColor = primaryYellow;

  // --- Customizable 8-Color Player Palette ---
  static const List<PlayerColorOption> playerColors = [
    PlayerColorOption(
      id: 'blue',
      name: 'Blue',
      fill: Color(0xFF0A84FF),
      textOnDark: Color(0xFF5AB0FF),
      textOnLight: Color(0xFF0060D6),
    ),
    PlayerColorOption(
      id: 'coral',
      name: 'Coral',
      fill: Color(0xFFFF5D7A),
      textOnDark: Color(0xFFFF8FA3),
      textOnLight: Color(0xFFC72A47),
    ),
    PlayerColorOption(
      id: 'emerald',
      name: 'Emerald',
      fill: Color(0xFF10B981),
      textOnDark: Color(0xFF34D399),
      textOnLight: Color(0xFF047857),
    ),
    PlayerColorOption(
      id: 'orange',
      name: 'Orange',
      fill: Color(0xFFFF8A00),
      textOnDark: Color(0xFFFFB04D),
      textOnLight: Color(0xFFC25E00),
    ),
    PlayerColorOption(
      id: 'cyan',
      name: 'Cyan',
      fill: Color(0xFF06B6D4),
      textOnDark: Color(0xFF22D3EE),
      textOnLight: Color(0xFF0E7490),
    ),
    PlayerColorOption(
      id: 'magenta',
      name: 'Magenta',
      fill: Color(0xFFEC4899),
      textOnDark: Color(0xFFF472B6),
      textOnLight: Color(0xFFBE185D),
    ),
    PlayerColorOption(
      id: 'lime',
      name: 'Lime',
      fill: Color(0xFF84CC16),
      textOnDark: Color(0xFFA3E635),
      textOnLight: Color(0xFF4D7C0F),
    ),
    PlayerColorOption(
      id: 'amber',
      name: 'Amber',
      fill: Color(0xFFF59E0B),
      textOnDark: Color(0xFFFBBF24),
      textOnLight: Color(0xFFB45309),
    ),
  ];

  static PlayerColorOption colorById(String? id) {
    if (id != null) {
      for (final c in playerColors) {
        if (c.id == id) return c;
      }
    }
    return playerColors.first;
  }

  /// Returns true if two player colors are identical or within 35° of hue.
  static bool colorsAreTooClose(PlayerColorOption a, PlayerColorOption b) {
    if (a.id == b.id) return true;
    final hueA = HSLColor.fromColor(a.fill).hue;
    final hueB = HSLColor.fromColor(b.fill).hue;
    final diff = (hueA - hueB).abs();
    final circularDiff = math.min(diff, 360.0 - diff);
    return circularDiff < 35.0;
  }

  /// Resolves player 1 and player 2 colors, falling back to default Blue & Coral
  /// when their shades are identical or too close.
  static ({PlayerColorOption p1, PlayerColorOption p2, bool didFallback})
      resolveMatchColors(String? p1Id, String? p2Id) {
    final c1 = colorById(p1Id ?? 'blue');
    final c2 = colorById(p2Id ?? 'coral');
    if (colorsAreTooClose(c1, c2)) {
      return (
        p1: colorById('blue'),
        p2: colorById('coral'),
        didFallback: true,
      );
    }
    return (p1: c1, p2: c2, didFallback: false);
  }

  // --- Radii & Spacing ---
  static const double screenPaddingH = 20.0;
  static const double screenPaddingTop = 20.0;
  static const double screenPaddingBottom = 24.0;
  static const double verticalGap = 16.0;

  static const double radiusCard = 22.0;
  static const double radiusBoard = 28.0;
  static const double radiusDialog = 28.0;
  static const double radiusMainCta = 20.0;
  static const double radiusBottomBtn = 18.0;
  static const double radiusSizeChip = 18.0;
  static const double radiusSegment = 14.0;
  static const double radiusIconBtn = 14.0;
  static const double radiusModeTile = 14.0;
  static const double radiusInput = 14.0;
  static const double radiusRoomCodeTile = 12.0;
  static const double radiusProgressSeg = 4.0;
  static const double borderWidth = 2.0;
  static const double minTouchTarget = 44.0;

  // --- Typography Helpers ---
  static TextStyle displayStyle({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
    bool tabularFigures = false,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? textPrimary,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures:
          tabularFigures ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static TextStyle bodyStyle({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? textPrimary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle sectionLabelStyle({Color? color}) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 13 * 0.08,
      color: color ?? textMuted,
    );
  }

  // --- Global ThemeData ---
  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final bg = dark ? darkBackground : lightBackground;
    final surf = dark ? const Color(0xFF121212) : const Color(0xFFF5F5F7);
    final surf2 = dark ? const Color(0xFF1F1F1F) : const Color(0xFFEDEDF0);
    final bdr = dark ? const Color(0xFF2C2C2E) : const Color(0xFFE1E1E6);
    final txt = dark ? const Color(0xFFFAFAFA) : const Color(0xFF111111);
    final muted = dark ? const Color(0xFFA1A1A6) : const Color(0xFF5F6368);

    final baseTextTheme = TextTheme(
      displayLarge: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w700, color: txt),
      displayMedium: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w700, color: txt),
      displaySmall: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w700, color: txt),
      headlineLarge: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w700, color: txt),
      headlineMedium: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w700, color: txt),
      headlineSmall: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w600, color: txt),
      titleLarge: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w600, color: txt),
      titleMedium: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w600, color: txt),
      titleSmall: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, color: txt),
      bodyLarge: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w500, color: txt),
      bodyMedium: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w400, color: txt),
      bodySmall: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w400, color: muted),
      labelLarge: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w600, color: txt),
      labelMedium: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, color: muted),
      labelSmall: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, color: muted),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: bg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primaryYellow,
        onPrimary: inkOnYellow,
        secondary: playerBlue,
        onSecondary: dark ? Colors.black : inkOnYellow,
        error: aiCoral,
        onError: dark ? Colors.black : inkOnYellow,
        surface: surf,
        onSurface: txt,
        outline: bdr,
      ),
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: txt),
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: txt,
        ),
      ),
      cardTheme: CardThemeData(
        color: surf,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: bdr, width: borderWidth),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surf,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        barrierColor: dark ? const Color(0xCC000000) : const Color(0x73000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusDialog),
          side: BorderSide(color: bdr, width: borderWidth),
        ),
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: txt,
        ),
        contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: muted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surf,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalBarrierColor:
            dark ? const Color(0xCC000000) : const Color(0x73000000),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(radiusDialog),
          ),
          side: BorderSide(color: bdr, width: borderWidth),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surf2,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          side: BorderSide(color: bdr, width: borderWidth),
        ),
        contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: txt,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: surf2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: bdr, width: 1.5),
        ),
        textStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: txt,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: bdr,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surf2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: muted,
        ),
        labelStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: muted,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: BorderSide(color: bdr, width: borderWidth),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: playerBlue, width: borderWidth),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: aiCoral, width: borderWidth),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: const BorderSide(color: aiCoral, width: borderWidth),
        ),
      ),
    );
  }
}
