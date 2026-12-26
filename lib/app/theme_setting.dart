import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark, or the device's setting (the default), kept across launches
/// in the app's preferences.
class ThemeSetting extends ValueNotifier<ThemeMode> {
  ThemeSetting([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync(),
        super(ThemeMode.system);

  final SharedPreferencesAsync _prefs;
  bool _chosen = false;

  static const _key = 'theme.mode';

  /// Restores the saved choice. If it can't be read, the device's setting
  /// stays.
  Future<void> load() async {
    try {
      final saved = await _prefs.getString(_key);
      final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
      if (mode != null && !_chosen) value = mode;
    } catch (e, stack) {
      _report(e, stack);
    }
  }

  Future<void> choose(ThemeMode mode) async {
    _chosen = true;
    value = mode;
    try {
      await _prefs.setString(_key, mode.name);
    } catch (e, stack) {
      _report(e, stack);
    }
  }

  static void _report(Object e, StackTrace stack) => FlutterError.reportError(
      FlutterErrorDetails(exception: e, stack: stack, library: 'theme setting'));
}
