import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Typography configuration.
///
/// English UI uses the platform's modern sans-serif (Roboto / SF Pro).
/// Bengali glyphs are resolved through [bengaliFontFamily] as a fallback so
/// mixed-script strings render conjuncts and Bengali numerals correctly once
/// the font file is added (see `assets/fonts/README.md` and `pubspec.yaml`).
abstract final class AppTypography {
  static const String bengaliFontFamily = 'LiAlinurTatsama';

  static const List<String> fallback = <String>[bengaliFontFamily];

  static TextTheme textTheme() {
    const base = TextStyle(
      color: AppColors.textPrimary,
      fontFamilyFallback: fallback,
      letterSpacing: 0.1,
    );
    return TextTheme(
      displaySmall: base.copyWith(fontSize: 30, fontWeight: FontWeight.w700),
      headlineSmall: base.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
      titleLarge: base.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleMedium: base.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      titleSmall: base.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      bodyLarge: base.copyWith(fontSize: 15),
      bodyMedium: base.copyWith(fontSize: 13, color: AppColors.textSecondary),
      bodySmall: base.copyWith(fontSize: 11, color: AppColors.textMuted),
      labelLarge: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: base.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
      labelSmall: base.copyWith(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      ),
    );
  }

  /// Monospaced digits for timecodes so text width never jitters.
  static const TextStyle timecode = TextStyle(
    color: AppColors.textPrimary,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    fontFamilyFallback: fallback,
  );
}
