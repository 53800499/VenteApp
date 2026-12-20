import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contrôleur de mode d'apparence (Clair, Sombre, Système) persisté localement.
class ThemeModeController extends ChangeNotifier {
  ThemeModeController(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;

  static const String keyThemeMode = 'ui_theme_mode';

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  void _load() {
    final saved = _prefs.getString(keyThemeMode);
    _themeMode = switch (saved) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      'light' => ThemeMode.light,
      _ => ThemeMode.light,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final raw = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await _prefs.setString(keyThemeMode, raw);
  }
}
