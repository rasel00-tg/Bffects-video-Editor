import 'package:material_ui/material_ui.dart';

/// Clean White Light Theme palette. Every colour used by the app is declared
/// here so theme surfaces, borders, and contrast stay consistent everywhere.
abstract final class AppColors {
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color control = Color(0xFFF3F5F9);
  static const Color controlHigh = Color(0xFFE5E9F0);
  static const Color divider = Color(0xFFE5E9F0);

  static const Color primary = Color(0xFF00B4E6);
  static const Color violet = Color(0xFF7C3AED);
  static const Color danger = Color(0xFFE11D48);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);

  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF5A6475);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color playhead = Color(0xFF111827);
  static const Color clipPlaceholder = Color(0xFFE5E9F0);

  static const LinearGradient accentGradient = LinearGradient(
    colors: [Color(0xFF00C6FF), Color(0xFF7C3AED)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
