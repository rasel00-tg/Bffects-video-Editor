import 'package:flutter/services.dart';

/// Centralised haptics so intensity can be tuned (or disabled) in one place.
abstract final class Haptics {
  static void selection() => HapticFeedback.selectionClick();

  static void light() => HapticFeedback.lightImpact();

  static void medium() => HapticFeedback.mediumImpact();
}
