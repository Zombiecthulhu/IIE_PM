import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/theme_preferences.dart';
import 'weather_settings_provider.dart';

const _themeKey = 'ui.theme.v1';

class AppThemeSettingsNotifier extends StateNotifier<AppThemeSettings> {
  AppThemeSettingsNotifier(this._storage) : super(_load(_storage));

  final SettingsStorage _storage;

  static AppThemeSettings _load(SettingsStorage storage) {
    final raw = storage.readString(_themeKey);
    if (raw == null || raw.isEmpty) {
      return const AppThemeSettings();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppThemeSettings.fromJson(map);
    } catch (_) {
      return const AppThemeSettings();
    }
  }

  Future<void> setBrightness(AppBrightnessPreference value) async {
    state = state.copyWith(brightness: value);
    await _persist();
  }

  Future<void> setPalette(AppPalettePreference value) async {
    state = state.copyWith(palette: value);
    await _persist();
  }

  Future<void> _persist() async {
    await _storage.writeString(_themeKey, jsonEncode(state.toJson()));
  }
}

final appThemeSettingsProvider =
    StateNotifierProvider<AppThemeSettingsNotifier, AppThemeSettings>((ref) {
  return AppThemeSettingsNotifier(ref.watch(settingsStorageProvider));
});
