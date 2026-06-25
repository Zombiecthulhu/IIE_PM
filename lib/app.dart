import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_page.dart';
import 'features/modules/timekeeping/kiosk/kiosk_mode_page.dart';
import 'shell/app_shell.dart';
import 'state/app_theme_settings_provider.dart';
import 'state/app_ui_settings_provider.dart';
import 'state/auth_invalidate_bridge.dart';
import 'state/auth_session_notifier.dart';
import 'state/kiosk_mode_provider.dart';

class InmanApp extends ConsumerWidget {
  const InmanApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final layoutDensity = ref.watch(appLayoutDensityProvider);
    final themeSettings = ref.watch(appThemeSettingsProvider);
    ref.watch(authInvalidateBridgeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(
        visualDensity: layoutDensity.visualDensity,
        palette: themeSettings.palette,
      ),
      darkTheme: AppTheme.dark(
        visualDensity: layoutDensity.visualDensity,
        palette: themeSettings.palette,
      ),
      themeMode: themeSettings.materialThemeMode,
      home: auth.canUseApp
          ? Consumer(
              builder: (context, ref, _) {
                final kiosk = ref.watch(kioskModeProvider);
                if (kiosk.active) return const KioskModePage();
                return const AppShell();
              },
            )
          : const LoginPage(),
    );
  }
}
