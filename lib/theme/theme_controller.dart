import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide theme controller. Drives `MaterialApp.themeMode` and persists
/// the user's choice via SharedPreferences so it survives restarts.
class ThemeController {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  static const _prefsKey = 'themeMode';

  /// Defaults to light on first launch.
  final ValueNotifier<ThemeMode> mode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  Future<void> setMode(ThemeMode m) async {
    mode.value = m;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, m.index);
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_prefsKey);
    if (saved != null && saved >= 0 && saved < ThemeMode.values.length) {
      mode.value = ThemeMode.values[saved];
    } else {
      mode.value = ThemeMode.light;
    }
  }
}
