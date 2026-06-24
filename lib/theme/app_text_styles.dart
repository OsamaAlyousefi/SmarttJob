import 'package:flutter/material.dart';

/// Font-family + size/weight tokens only. The text color is intentionally
/// omitted so `DefaultTextStyle` (driven by `ThemeData.textTheme`) paints
/// each `Text` widget with the correct per-theme color (dark in light
/// mode, white in dark mode). Call sites that need a different color can
/// still use `.copyWith(color: …)` — e.g. `AppColors.subtext` for muted
/// copy or `scheme.onSurface.withOpacity(0.65)` for theme-aware muted.
class AppTextStyles {
  AppTextStyles._();

  static const String _display = 'Sora';
  static const String _body = 'Inter';

  static const TextStyle displayLg = TextStyle(
    fontFamily: _display,
    fontSize: 42,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );

  static const TextStyle displayMd = TextStyle(
    fontFamily: _display,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
  );

  static const TextStyle displaySm = TextStyle(
    fontFamily: _display,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
  );

  static const TextStyle headline = TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(
    fontFamily: _body,
    fontSize: 14,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle bodySm = TextStyle(
    fontFamily: _body,
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle label = TextStyle(
    fontFamily: _body,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
  );
}
