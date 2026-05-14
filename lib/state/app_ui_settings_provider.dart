import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'weather_settings_provider.dart';

const _uiLayoutKey = 'ui.layout.v1';

enum AppLayoutDensity {
  compact,
  comfortable;

  VisualDensity get visualDensity => switch (this) {
        AppLayoutDensity.comfortable =>
          const VisualDensity(horizontal: 0, vertical: 0),
        AppLayoutDensity.compact => VisualDensity.compact,
      };
}

class AppLayoutDensityNotifier extends StateNotifier<AppLayoutDensity> {
  AppLayoutDensityNotifier(this._storage) : super(_load(_storage));

  final SettingsStorage _storage;

  static AppLayoutDensity _load(SettingsStorage storage) {
    final raw = storage.readString(_uiLayoutKey);
    if (raw == null || raw.isEmpty) return AppLayoutDensity.compact;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final name = map['density'] as String?;
      if (name == AppLayoutDensity.comfortable.name) {
        return AppLayoutDensity.comfortable;
      }
    } catch (_) {}
    return AppLayoutDensity.compact;
  }

  Future<void> setDensity(AppLayoutDensity value) async {
    state = value;
    await _storage.writeString(
      _uiLayoutKey,
      jsonEncode({'density': value.name}),
    );
  }
}

final appLayoutDensityProvider =
    StateNotifierProvider<AppLayoutDensityNotifier, AppLayoutDensity>((ref) {
  return AppLayoutDensityNotifier(ref.watch(settingsStorageProvider));
});
