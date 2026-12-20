import 'package:flutter/services.dart';

/// Centralized HyperOS / iOS-style tiered haptic feedback engine.
class Haptics {
  const Haptics._();

  static void tap() {
    HapticFeedback.selectionClick();
  }

  static void light() {
    HapticFeedback.lightImpact();
  }

  static void medium() {
    HapticFeedback.mediumImpact();
  }

  static void heavy() {
    HapticFeedback.heavyImpact();
  }
}
