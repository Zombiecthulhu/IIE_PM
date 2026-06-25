import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/layout_breakpoints.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/modules/all_projects_page.dart';
import '../features/modules/calendar_page.dart';
import '../features/modules/change_orders_module_page.dart';
import '../features/modules/daily_logs_page.dart';
import '../features/modules/directory_page.dart';
import '../features/modules/files_photos_module_page.dart';
import '../features/modules/fleet_page.dart';
import '../features/modules/punchlist_module_page.dart';
import '../features/modules/timekeeping/timekeeping_page.dart';
import '../features/modules/time_cards_page.dart';
import '../features/modules/users_page.dart';
import '../features/modules/settings_page.dart';
import '../features/project/project_page.dart';
import '../state/active_module_provider.dart';
import '../state/active_project_provider.dart';
import '../state/module_permissions.dart';
import 'global_nav_bar.dart';
import 'info_bar.dart';

/// Persistent layout: Global Nav Bar + Info Bar always on top, body swaps
/// between three states (priority order):
///   1. Active module page (selected via Menu) — overrides everything
///   2. Project workspace (when [activeProjectProvider] is set)
///   3. Dashboard (default)
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeModule = ref.watch(activeModuleProvider);
    final activeProject = ref.watch(activeProjectProvider);
    final allowed = ref.watch(allowedModulesProvider);

    ref.listen<Set<AppModule>>(allowedModulesProvider, (_, allowedNext) {
      final m = ref.read(activeModuleProvider);
      if (m != null && !allowedNext.contains(m)) {
        ref.read(activeModuleProvider.notifier).state = null;
      }
    });

    if (activeModule != null && !allowed.contains(activeModule)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(activeModuleProvider.notifier).state = null;
      });
    }

    final body = activeModule != null
        ? _moduleBody(activeModule)
        : (activeProject == null ? const DashboardPage() : const ProjectPage());

    final shellBody = activeProject != null && activeModule == null
        ? body
        : LayoutBuilder(
            builder: (context, c) {
              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal:
                      AppBreakpoints.pageHorizontalPadding(c.maxWidth),
                ),
                child: body,
              );
            },
          );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            const GlobalNavBar(),
            const InfoBar(),
            Expanded(child: shellBody),
          ],
        ),
      ),
    );
  }

  Widget _moduleBody(AppModule m) {
    return switch (m) {
      AppModule.allProjects => const AllProjectsPage(),
      AppModule.directory => const DirectoryPage(),
      AppModule.punchlist => const PunchlistModulePage(),
      AppModule.changeOrders => const ChangeOrdersModulePage(),
      AppModule.timekeeping => const TimekeepingPage(),
      AppModule.timeCards => const TimeCardsPage(),
      AppModule.dailyLogs => const DailyLogsPage(),
      AppModule.calendar => const CalendarPage(),
      AppModule.filesPhotos => const FilesPhotosModulePage(),
      AppModule.users => const UsersPage(),
      AppModule.fleet => const FleetPage(),
      AppModule.settings => const SettingsPage(),
    };
  }
}
