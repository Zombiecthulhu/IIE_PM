import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_preferences.dart';
import '../../state/active_module_provider.dart';
import '../../state/app_theme_settings_provider.dart';
import '../../state/app_ui_settings_provider.dart';
import '../../state/baserow_reachability_notifier.dart';
import '../../state/dashboard_settings_provider.dart';
import '../dashboard/widgets/weather_settings_dialog.dart';

/// Global preferences: layout, dashboard, weather, connectivity, about.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = ref.watch(appLayoutDensityProvider);
    final cards = ref.watch(dashboardCardsProvider);
    final reach = ref.watch(baserowReachabilityProvider);
    final themeSettings = ref.watch(appThemeSettingsProvider);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Close settings',
              onPressed: () =>
                  ref.read(activeModuleProvider.notifier).state = null,
              icon: Icon(Icons.close, color: scheme.primary),
            ),
            Expanded(
              child: Text(
                'Settings',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: scheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _settingsSectionTitle(context, 'Appearance'),
        Card(
          child: Column(
            children: [
              RadioListTile<AppBrightnessPreference>(
                title: const Text('Light'),
                subtitle: const Text('Always use light theme'),
                value: AppBrightnessPreference.light,
                groupValue: themeSettings.brightness,
                onChanged: (v) {
                  if (v != null) {
                    ref
                        .read(appThemeSettingsProvider.notifier)
                        .setBrightness(v);
                  }
                },
              ),
              const Divider(height: 1),
              RadioListTile<AppBrightnessPreference>(
                title: const Text('Dark'),
                subtitle: const Text('Always use dark theme'),
                value: AppBrightnessPreference.dark,
                groupValue: themeSettings.brightness,
                onChanged: (v) {
                  if (v != null) {
                    ref
                        .read(appThemeSettingsProvider.notifier)
                        .setBrightness(v);
                  }
                },
              ),
              const Divider(height: 1),
              RadioListTile<AppBrightnessPreference>(
                title: const Text('Use device setting'),
                subtitle: const Text('Match system light or dark mode'),
                value: AppBrightnessPreference.system,
                groupValue: themeSettings.brightness,
                onChanged: (v) {
                  if (v != null) {
                    ref
                        .read(appThemeSettingsProvider.notifier)
                        .setBrightness(v);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              RadioListTile<AppPalettePreference>(
                title: const Text('Industrial'),
                subtitle: const Text('Navy primary with safety orange accent'),
                value: AppPalettePreference.industrial,
                groupValue: themeSettings.palette,
                onChanged: (v) {
                  if (v != null) {
                    ref.read(appThemeSettingsProvider.notifier).setPalette(v);
                  }
                },
              ),
              const Divider(height: 1),
              RadioListTile<AppPalettePreference>(
                title: const Text('Slate'),
                subtitle: const Text('Blue-gray primary'),
                value: AppPalettePreference.slate,
                groupValue: themeSettings.palette,
                onChanged: (v) {
                  if (v != null) {
                    ref.read(appThemeSettingsProvider.notifier).setPalette(v);
                  }
                },
              ),
              const Divider(height: 1),
              RadioListTile<AppPalettePreference>(
                title: const Text('Ocean'),
                subtitle: const Text('Teal primary'),
                value: AppPalettePreference.ocean,
                groupValue: themeSettings.palette,
                onChanged: (v) {
                  if (v != null) {
                    ref.read(appThemeSettingsProvider.notifier).setPalette(v);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: SwitchListTile.adaptive(
            title: const Text('Comfortable layout'),
            subtitle: const Text(
              'Larger spacing and tap targets (compact is the ERP default)',
            ),
            value: density == AppLayoutDensity.comfortable,
            onChanged: (v) => ref.read(appLayoutDensityProvider.notifier).setDensity(
                  v ? AppLayoutDensity.comfortable : AppLayoutDensity.compact,
                ),
          ),
        ),
        const SizedBox(height: 16),
        _settingsSectionTitle(context, 'Dashboard'),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < DashboardCardId.values.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: Text(DashboardCardId.values[i].label),
                  value: cards.contains(DashboardCardId.values[i]),
                  onChanged: (on) => ref
                      .read(dashboardCardsProvider.notifier)
                      .toggle(DashboardCardId.values[i], on),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.refresh, color: scheme.primary),
                title: const Text('Reset dashboard widgets'),
                onTap: () =>
                    ref.read(dashboardCardsProvider.notifier).resetDefaults(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _settingsSectionTitle(context, 'Weather'),
        Card(
          child: ListTile(
            leading: Icon(Icons.wb_sunny_outlined, color: scheme.primary),
            title: const Text('Dashboard weather cities'),
            subtitle: const Text('Up to three locations on the dashboard'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => WeatherSettingsDialog.show(context),
          ),
        ),
        const SizedBox(height: 16),
        _settingsSectionTitle(context, 'Data & connectivity'),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(
                  Icons.cloud_done_outlined,
                  color: switch (reach.phase) {
                    ReachPhase.online => AppColors.statusActive,
                    ReachPhase.offline => Colors.red.shade700,
                    _ => AppColors.textSecondary,
                  },
                ),
                title: const Text('Baserow status'),
                subtitle: Text(
                  switch (reach.phase) {
                    ReachPhase.unknown => 'Not checked yet',
                    ReachPhase.checking => 'Checking…',
                    ReachPhase.online => 'Reachable',
                    ReachPhase.offline =>
                      reach.detail ?? 'Unreachable',
                  },
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.sync, color: scheme.primary),
                title: const Text('Test connection now'),
                onTap: () async {
                  await ref
                      .read(baserowReachabilityProvider.notifier)
                      .checkNow();
                  if (!context.mounted) return;
                  final r = ref.read(baserowReachabilityProvider);
                  final msg = switch (r.phase) {
                    ReachPhase.online => 'Baserow is reachable.',
                    ReachPhase.offline =>
                      r.detail ?? 'Still cannot reach Baserow.',
                    _ => 'Check finished.',
                  };
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(msg)),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _settingsSectionTitle(context, 'About'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Version ${AppConstants.appVersion}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  AppConstants.baserowBaseUrl,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Widget _settingsSectionTitle(BuildContext context, String text) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.0,
        color: Theme.of(context)
            .colorScheme
            .onSurface
            .withValues(alpha: 0.55),
      ),
    ),
  );
}
