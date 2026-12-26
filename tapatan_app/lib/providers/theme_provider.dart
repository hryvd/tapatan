import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/tokens.dart';

/// Persisted appearance mode (`ThemeMode.light` | `ThemeMode.dark`) synchronized
/// across `BantayApp`, `ProfileScreen`, `HomeScreen`, and `CardTapPopupScreen`.
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const prefsKey = 'tapatan_theme_mode_v1';

  bool _mutated = false;

  ThemeModeNotifier() : super(ThemeMode.light) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || _mutated || !mounted) return;
      final mode = raw == 'dark' ? ThemeMode.dark : ThemeMode.light;
      T.setDarkMode(mode == ThemeMode.dark);
      state = mode;
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _mutated = true;
    T.setDarkMode(mode == ThemeMode.dark);
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        mode == ThemeMode.dark ? 'dark' : 'light',
      );
    } catch (_) {}
  }

  Future<void> setDarkMode(bool dark) =>
      setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);

  Future<void> toggle() =>
      setThemeMode(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);
