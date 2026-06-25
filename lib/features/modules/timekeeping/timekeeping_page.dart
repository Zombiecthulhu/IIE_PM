import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../state/timekeeping_permissions.dart';
import 'daily_time_sheet_tab.dart';
import 'kiosk_tab.dart';
import 'manage_attendance_tab.dart';
import 'time_reports_tab.dart';

/// Global Menu: kiosk, bulk timesheet grid, attendance management, payroll prep.
class TimekeepingPage extends ConsumerWidget {
  const TimekeepingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = ref.watch(timekeepingTabsProvider);
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Timekeeping'),
          bottom: TabBar(
            isScrollable: tabs.length > 3,
            tabs: [
              for (final t in tabs)
                Tab(
                  text: timekeepingTabLabel(t),
                  icon: Icon(timekeepingTabIcon(t)),
                ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            for (final t in tabs) _tabBody(t),
          ],
        ),
      ),
    );
  }

  Widget _tabBody(TimekeepingTab tab) {
    return switch (tab) {
      TimekeepingTab.kiosk => const KioskTab(),
      TimekeepingTab.attendance => const ManageAttendanceTab(),
      TimekeepingTab.timesheet => const DailyTimeSheetTab(),
      TimekeepingTab.timeReports => const TimeReportsTab(),
    };
  }
}
