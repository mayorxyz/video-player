import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kinetik Player dark obsidian design tokens matching src/index.css.
abstract final class KinetikColors {
  // Brand & Accent
  static const Color accent = Color(0xFFF95D1E);
  static const Color accentHover = Color(0xFFFD6D34);
  static const Color accentDim = Color(0xFFAB3600);
  static const Color accentSoft = Color(0xFFFFEDE8);
  static const Color accentMuted = Color(0xFFFFB59C);
  static const Color accentOnContainer = Color(0xFF1D0400);
  static const Color boostRed = Color(0xFFFF3B30);
  static const Color boostLabel = Color(0xFFFF8A4C);

  // Obsidian Dark Surfaces
  static const Color obsidian = Color(0xFF141518);
  static const Color obsidianSurface = Color(0xFF23252A);
  static const Color surfaceLowest = Color(0xFF0C0E0F);
  static const Color surfaceBase = Color(0xFF121415);
  static const Color surfaceLow = Color(0xFF1A1C1D);
  static const Color surfaceContainer = Color(0xFF1E2021);
  static const Color surfaceHigh = Color(0xFF282A2B);
  static const Color surfaceHighest = Color(0xFF333536);
  static const Color surfaceBright = Color(0xFF38393A);

  // Foreground & Outlines
  static const Color onSurface = Color(0xFFE2E2E3);
  static const Color onSurfaceVariant = Color(0xFFC7C6CB);
  static const Color outline = Color(0xFF909095);
  static const Color outlineVariant = Color(0xFF46464A);
  static const Color primary = Color(0xFFC7C6CA);
  static const Color onPrimary = Color(0xFF2F3033);

  // Hardware control surfaces
  static const Color controlSurface = Color(0xFF222428);
  static const Color controlRing = Color(0xFF32343A);
  static const Color pillCream = Color(0xFFF2EFE9);

  // Semantic
  static const Color error = Color(0xFFFFB4AB);
  static const Color errorContainer = Color(0xFF93000A);
  static const Color onErrorContainer = Color(0xFFFFDAD6);
  static const Color playerBlack = Color(0xFF000000);
  static const Color success = Color(0xFF34D399);
}

abstract final class KinetikTheme {
  static TextStyle displayStyle({
    double size = 28,
    FontWeight weight = FontWeight.w700,
    Color color = KinetikColors.onSurface,
    double height = 1.2,
    double letterSpacing = -0.3,
  }) {
    return GoogleFonts.mulish(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle bodyStyle({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color color = KinetikColors.onSurface,
    double? height,
  }) {
    return GoogleFonts.instrumentSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  static TextStyle monoStyle({
    double size = 12,
    FontWeight weight = FontWeight.w500,
    Color color = KinetikColors.onSurfaceVariant,
  }) {
    return GoogleFonts.splineSansMono(
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData darkTheme() {
    final baseText = GoogleFonts.instrumentSansTextTheme(
      ThemeData.dark(useMaterial3: true).textTheme,
    ).apply(
      bodyColor: KinetikColors.onSurface,
      displayColor: KinetikColors.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: KinetikColors.surfaceBase,
      canvasColor: KinetikColors.surfaceLowest,
      colorScheme: const ColorScheme.dark(
        primary: KinetikColors.accent,
        onPrimary: KinetikColors.accentOnContainer,
        secondary: KinetikColors.primary,
        onSecondary: KinetikColors.onPrimary,
        surface: KinetikColors.surfaceLow,
        onSurface: KinetikColors.onSurface,
        onSurfaceVariant: KinetikColors.onSurfaceVariant,
        outline: KinetikColors.outline,
        outlineVariant: KinetikColors.outlineVariant,
        error: KinetikColors.error,
        errorContainer: KinetikColors.errorContainer,
        onErrorContainer: KinetikColors.onErrorContainer,
      ),
      textTheme: baseText,
      dividerColor: KinetikColors.outlineVariant.withValues(alpha: 0.25),
      dialogTheme: const DialogThemeData(
        backgroundColor: KinetikColors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: KinetikColors.accent,
        inactiveTrackColor: KinetikColors.surfaceHighest,
        thumbColor: KinetikColors.accent,
        overlayColor: KinetikColors.accent.withValues(alpha: 0.16),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(999),
        thumbColor: WidgetStateProperty.all(KinetikColors.surfaceHighest),
      ),
    );
  }
}
