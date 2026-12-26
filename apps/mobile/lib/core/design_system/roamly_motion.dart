import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Authentic Apple Spring Physics & Emil Kowalski UI motion tokens.
abstract final class RoamlyMotion {
  /// Emil Kowalski duration scale (UI transitions strictly < 300ms; drawers 200-500ms).
  static const Duration feedback = Duration(milliseconds: 140);
  static const Duration ui = Duration(milliseconds: 200);
  static const Duration fast = Duration(milliseconds: 220);
  static const Duration drawer = Duration(milliseconds: 320);
  static const Duration medium = Duration(milliseconds: 340);
  static const Duration slow = Duration(milliseconds: 500);

  /// Emil Kowalski exact cubic-bezier curves (never approximate, never ease-in on UI).
  static const Curve easeOut = Cubic(0.23, 1.0, 0.32, 1.0);
  static const Curve easeInOut = Cubic(0.77, 0.0, 0.175, 1.0);
  static const Curve easeDrawer = Cubic(0.32, 0.72, 0.0, 1.0);

  /// Legacy aliases kept aligned with iOS fluid motion.
  static const Curve appleSpring = easeOut;
  static const Curve glassSlide = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve gentleOut = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Real physical SpringDescriptions for interruptible, velocity-preserving animations.
  static const SpringDescription dockSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 26.0,
  );

  static const SpringDescription pressSpring = SpringDescription(
    mass: 0.9,
    stiffness: 460.0,
    damping: 28.0,
  );

  static const SpringDescription bounceSpring = SpringDescription(
    mass: 0.85,
    stiffness: 380.0,
    damping: 18.0,
  );

  static bool reduceMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

abstract final class RoamlyHaptics {
  static void selection() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
}
