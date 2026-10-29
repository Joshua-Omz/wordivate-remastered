import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/theme/app_colors.dart';
import 'package:wordivate/core/theme/app_theme.dart';
import 'package:wordivate/core/theme/app_typography.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Theme & Design Tokens Test Suite', () {
    test('AppColors defines required AMOLED and Light palette tokens', () {
      expect(AppColors.primary, const Color(0xFF6366F1));
      expect(AppColors.accent, const Color(0xFF22D3EE)); // Cyan
      expect(AppColors.success, const Color(0xFF4EC9B0)); // Mint
      expect(AppColors.darkSurface, const Color(0xFF111111)); // AMOLED surface
      expect(AppColors.lightSurface, const Color(0xFFFFFFFF));
    });

    test('AppTypography generates compliant text hierarchy for Dark mode', () {
      final darkTextTheme = AppTypography.createTextTheme(
        Brightness.dark,
        useGoogleFonts: false,
      );
      expect(darkTextTheme.displayLarge?.fontSize, 32);
      expect(darkTextTheme.displayMedium?.fontSize, 24);
      expect(darkTextTheme.titleMedium?.fontSize, 18);
      expect(darkTextTheme.bodyLarge?.fontSize, 16);
      expect(darkTextTheme.bodyMedium?.fontSize, 14);
      expect(darkTextTheme.labelLarge?.fontSize, 14);
      expect(darkTextTheme.labelSmall?.fontSize, 12);
    });

    test('AppTheme creates valid ThemeData with Material 3 enabled', () {
      final darkTheme = AppTheme.buildDarkTheme(useGoogleFonts: false);
      expect(darkTheme.useMaterial3, isTrue);
      expect(darkTheme.brightness, Brightness.dark);
      expect(darkTheme.scaffoldBackgroundColor, AppColors.darkBackground);
      expect(darkTheme.colorScheme.primary, AppColors.primary);
      expect(darkTheme.colorScheme.surface, AppColors.darkSurface);

      final lightTheme = AppTheme.buildLightTheme(useGoogleFonts: false);
      expect(lightTheme.useMaterial3, isTrue);
      expect(lightTheme.brightness, Brightness.light);
      expect(lightTheme.scaffoldBackgroundColor, AppColors.lightBackground);
    });
  });
}
