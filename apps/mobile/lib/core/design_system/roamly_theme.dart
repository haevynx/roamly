import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Roamly Luxury Travel Theme:
/// Airy Porcelain (#F3F5F8) + Pure White Cards + Obsidian (#141518) + Pastel-Neon Lime (#DCF95C).
abstract final class AppleColors {
  static const Color lime = Color(0xFFDCF95C);
  static const Color limeMuted = Color(0xFFCBE84B);
  static const Color obsidian = Color(0xFF141518);
  static const Color obsidianSoft = Color(0xFF1E2025);

  static const Color blue = Color(0xFF3B82C4);
  static const Color coral = Color(0xFFFF4D4F);
  static const Color starYellow = Color(0xFFFFC107);
  static const Color green = Color(0xFF34C759);

  // Light Mode Surfaces
  static const Color lightGroupedBg = Color(0xFFF3F5F8);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSubtleField = Color(0xFFF5F7FA);
  static const Color lightLabel = Color(0xFF141518);
  static const Color lightSecondaryLabel = Color(0xFF7A808A);
  static const Color lightTertiaryLabel = Color(0xFFA6ACB6);
  static const Color lightSeparator = Color(0x14141518);
  static const Color lightFill = Color(0xFFEDF0F5);

  // Dark OLED Surfaces
  static const Color darkGroupedBg = Color(0xFF0B0C0F);
  static const Color darkCard = Color(0xFF16181D);
  static const Color darkSubtleField = Color(0xFF1F222A);
  static const Color darkLabel = Color(0xFFF7F8FA);
  static const Color darkSecondaryLabel = Color(0xFF9EA4B0);
  static const Color darkTertiaryLabel = Color(0xFF636874);
  static const Color darkSeparator = Color(0x26FFFFFF);
  static const Color darkFill = Color(0xFF23262F);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color groupedBg(BuildContext context) =>
      isDark(context) ? darkGroupedBg : lightGroupedBg;

  static Color card(BuildContext context) =>
      isDark(context) ? darkCard : lightCard;

  static Color subtleField(BuildContext context) =>
      isDark(context) ? darkSubtleField : lightSubtleField;

  static Color label(BuildContext context) =>
      isDark(context) ? darkLabel : lightLabel;

  static Color secondaryLabel(BuildContext context) =>
      isDark(context) ? darkSecondaryLabel : lightSecondaryLabel;

  static Color tertiaryLabel(BuildContext context) =>
      isDark(context) ? darkTertiaryLabel : lightTertiaryLabel;

  static Color separator(BuildContext context) =>
      isDark(context) ? darkSeparator : lightSeparator;

  static Color fill(BuildContext context) =>
      isDark(context) ? darkFill : lightFill;
}

abstract final class RoamlyTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppleColors.obsidian,
      secondary: AppleColors.lime,
      surface: AppleColors.lightCard,
      onSurface: AppleColors.lightLabel,
      error: AppleColors.coral,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppleColors.lightGroupedBg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: AppleColors.lightSeparator,
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: AppleColors.obsidian,
      ),
      textTheme: _textTheme(
        AppleColors.lightLabel,
        AppleColors.lightSecondaryLabel,
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppleColors.lime,
      secondary: AppleColors.blue,
      surface: AppleColors.darkCard,
      onSurface: AppleColors.darkLabel,
      error: AppleColors.coral,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppleColors.darkGroupedBg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: AppleColors.darkSeparator,
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: AppleColors.lime,
      ),
      textTheme: _textTheme(
        AppleColors.darkLabel,
        AppleColors.darkSecondaryLabel,
      ),
    );
  }

  /// Airy geometric Plus Jakarta Sans typography (supports Vietnamese natively, w400-w600 elegance).
  static TextTheme _textTheme(Color primary, Color secondary) {
    return GoogleFonts.plusJakartaSansTextTheme(
      TextTheme(
        displaySmall: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.9,
          height: 1.18,
          color: primary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.6,
          height: 1.2,
          color: primary,
        ),
        headlineSmall: TextStyle(
          fontSize: 17.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.35,
          height: 1.22,
          color: primary,
        ),
        titleMedium: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.25,
          height: 1.25,
          color: primary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.15,
          height: 1.38,
          color: primary,
        ),
        bodySmall: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.05,
          height: 1.32,
          color: secondary,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: secondary,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: secondary,
        ),
      ),
    );
  }
}
