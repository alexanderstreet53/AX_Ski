import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens for the ski resort template.
/// Swap these to re-skin the app for a different resort.
class SkiColors {
  static const Color bg = Color(0xFF0F172A);
  static const Color bg2 = Color(0xFF1E293B);
  static const Color slate = Color(0xFF1A2D4D);
  static const Color glass = Color(0x991E293B); // 60% alpha
  static const Color glassBorder = Color(0x14FFFFFF); // 8%
  static const Color glassLight = Color(0x0FFFFFFF); // 6%
  static const Color text = Color(0xFFF8FAFC);
  static const Color text2 = Color(0xFF94A3B8);
  static const Color text3 = Color(0xFF475569);
  static const Color violet = Color(0xFF8B5CF6);
  static const Color ice = Color(0xFF38BDF8);
  static const Color mint = Color(0xFF34D399);
  static const Color electric = Color(0xFF3B82F6);
  static const Color green = Color(0xFF22C55E);
  static const Color red = Color(0xFFEF4444);
  static const Color orange = Color(0xFFFF7A00);
  static const Color amber = Color(0xFFF59E0B);
  static const Color snow = Color(0xFFF0F4FA);
}

class CairngormTheme {
  static ThemeData dark() {
    final cs = ColorScheme.dark(
      surface: SkiColors.bg,
      onSurface: SkiColors.text,
      primary: SkiColors.violet,
      onPrimary: Colors.white,
      secondary: SkiColors.ice,
      tertiary: SkiColors.mint,
      error: SkiColors.red,
      outline: SkiColors.glassBorder,
      outlineVariant: SkiColors.text3,
      surfaceContainerLow: SkiColors.bg2,
      surfaceContainerHigh: SkiColors.slate,
    );

    final base = ThemeData(colorScheme: cs, useMaterial3: true);

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        .apply(bodyColor: cs.onSurface, displayColor: cs.onSurface)
        .copyWith(
      titleLarge: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
      titleMedium: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
      titleSmall: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
      labelLarge: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
    );

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: SkiColors.bg,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: SkiColors.glass,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: SkiColors.glassBorder),
        ),
      ),
      dividerTheme: DividerThemeData(
        thickness: 1, space: 1,
        color: SkiColors.glassBorder,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SkiColors.violet,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? SkiColors.violet : null),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? SkiColors.violet.withValues(alpha: 0.3) : null),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: SkiColors.violet,
        thumbColor: SkiColors.violet,
        inactiveTrackColor: SkiColors.violet.withValues(alpha: 0.15),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SkiColors.bg2,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  // Light theme redirects to dark since the design is dark-first
  static ThemeData light() => dark();
}
