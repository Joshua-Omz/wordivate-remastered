import 'package:flutter/material.dart';

/// Semantic color palette for the Wordivate application.
/// Grounded in the AMOLED dark theme (#111111 surfaces) and clean light theme.
class AppColors {
  AppColors._();

  // Brand Accents
  static const Color primary = Color(0xFF6366F1); // Indigo
  static const Color primaryLight = Color(0xFF818CF8);
  static const Color primaryDark = Color(0xFF4F46E5);
  static const Color secondary = Color(0xFF8B5CF6); // Purple
  static const Color accent = Color(0xFF22D3EE); // Cyan (Learning status)

  // Status & Feedback
  static const Color success = Color(0xFF4EC9B0); // Mint (Committed badge)
  static const Color successLight = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B); // Amber (Needs review)
  static const Color error = Color(0xFFEF4444); // Red (Validation / alerts)

  // Dark Theme Palette (Default AMOLED)
  static const Color darkBackground = Color(0xFF09090B); // Near-black deep background
  static const Color darkSurface = Color(0xFF111111); // Elevated cards & sheets
  static const Color darkSurfaceElevated = Color(0xFF18181B);
  static const Color darkSurfaceBorder = Color(0xFF1F1F1F);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFA1A1AA);
  static const Color darkTextMuted = Color(0xFF687280);

  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF9FAFB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF3F4F6);
  static const Color lightSurfaceBorder = Color(0xFFE5E7EB);
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF4B5563);
  static const Color lightTextMuted = Color(0xFF9CA3AF);
}
