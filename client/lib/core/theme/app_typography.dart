import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography hierarchy for Wordivate using the Inter font family.
/// Optical tracking and weights adhere to the UI Visual System.
class AppTypography {
  AppTypography._();

  static TextStyle _style({
    required double fontSize,
    required FontWeight fontWeight,
    required double letterSpacing,
    required Color color,
    double? height,
    bool useGoogleFonts = true,
  }) {
    if (useGoogleFonts) {
      return GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
      );
    }
    return TextStyle(
      fontFamily: 'Inter',
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: color,
      height: height,
    );
  }

  static TextTheme createTextTheme(Brightness brightness, {bool useGoogleFonts = true}) {
    final bool isDark = brightness == Brightness.dark;
    final Color textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final Color textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final Color textMuted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return TextTheme(
      // Display / H1 (Captured headword, splash)
      displayLarge: _style(
        fontSize: 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.0,
        color: textPrimary,
        useGoogleFonts: useGoogleFonts,
      ),
      // Display / H2 (Screen titles)
      displayMedium: _style(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.0,
        color: textPrimary,
        useGoogleFonts: useGoogleFonts,
      ),
      // Title / H3 (Section headers, word card titles)
      titleMedium: _style(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        color: textPrimary,
        useGoogleFonts: useGoogleFonts,
      ),
      // Body Large (Socratic dialogue, definitions)
      bodyLarge: _style(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.5,
        color: textPrimary,
        useGoogleFonts: useGoogleFonts,
      ),
      // Body Medium (Explanations, IPA transcriptions)
      bodyMedium: _style(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.4,
        color: textSecondary,
        useGoogleFonts: useGoogleFonts,
      ),
      // Label Large (Buttons, chips)
      labelLarge: _style(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: textPrimary,
        useGoogleFonts: useGoogleFonts,
      ),
      // Label Small (Status pills, metadata badges)
      labelSmall: _style(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: textMuted,
        useGoogleFonts: useGoogleFonts,
      ),
    );
  }
}
