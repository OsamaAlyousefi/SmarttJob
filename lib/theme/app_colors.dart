import 'package:flutter/material.dart';

/// Legacy color tokens, now aligned with the new SmartJob design system
/// palette. Widgets that still reference `AppColors.*` directly will pick
/// up the new values automatically; the `*Of(context)` helpers resolve
/// per-theme so dark mode reads from the active ColorScheme.
class AppColors {
  AppColors._();

  // Core brand — refined teal per spec
  static const Color midnight = Color(0xFF1E1A13); // textPrimary (light)
  static const Color teal = Color(0xFF0A8379); // accent (light)
  static const Color sand = Color(0xFFCA8A10); // warning
  static const Color coral = Color(0xFFCB473F); // error

  // Surfaces — light mode values (dark mode uses *Of helpers below)
  static const Color canvas = Color(0xFFF9F5ED); // scaffold bg
  static const Color surface = Color(0xFFFEFBF6); // card
  static const Color surfaceMuted = Color(0xFFF3EEE3); // sunken / input fill
  static const Color stroke = Color(0xFFDEDAD2); // border

  // Text — light mode values
  static const Color textPrimary = Color(0xFF1E1A13);
  static const Color subtext = Color(0xFF504D46);

  /// Theme-aware muted / secondary text color.
  static Color subtextOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  /// Theme-aware primary text color.
  static Color textPrimaryOf(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  // Feedback
  static const Color success = Color(0xFF3D8E53);
  static const Color warning = Color(0xFFCA8A10);
  static const Color info = Color(0xFF4C759F);
}
