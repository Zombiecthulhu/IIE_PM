import 'package:flutter/material.dart';

/// Light / dark / follow OS.
enum AppBrightnessPreference {
  light,
  dark,
  system,
}

/// Primary seed for ColorScheme (light + dark).
enum AppPalettePreference {
  industrial,
  slate,
  ocean,
}

class AppThemeSettings {
  const AppThemeSettings({
    this.brightness = AppBrightnessPreference.light,
    this.palette = AppPalettePreference.industrial,
  });

  final AppBrightnessPreference brightness;
  final AppPalettePreference palette;

  ThemeMode get materialThemeMode => switch (brightness) {
        AppBrightnessPreference.light => ThemeMode.light,
        AppBrightnessPreference.dark => ThemeMode.dark,
        AppBrightnessPreference.system => ThemeMode.system,
      };

  AppThemeSettings copyWith({
    AppBrightnessPreference? brightness,
    AppPalettePreference? palette,
  }) {
    return AppThemeSettings(
      brightness: brightness ?? this.brightness,
      palette: palette ?? this.palette,
    );
  }

  Map<String, dynamic> toJson() => {
        'brightness': brightness.name,
        'palette': palette.name,
      };

  static AppThemeSettings fromJson(Map<String, dynamic> map) {
    AppBrightnessPreference b = AppBrightnessPreference.light;
    final br = map['brightness'] as String?;
    if (br != null) {
      b = AppBrightnessPreference.values.firstWhere(
        (e) => e.name == br,
        orElse: () => AppBrightnessPreference.light,
      );
    }
    AppPalettePreference p = AppPalettePreference.industrial;
    final pr = map['palette'] as String?;
    if (pr != null) {
      p = AppPalettePreference.values.firstWhere(
        (e) => e.name == pr,
        orElse: () => AppPalettePreference.industrial,
      );
    }
    return AppThemeSettings(brightness: b, palette: p);
  }
}
