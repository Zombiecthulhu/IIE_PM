import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_session_notifier.dart';
import '../features/modules/timekeeping/timekeeping_helpers.dart';

enum TimekeepingTab { kiosk, attendance, timesheet, timeReports }

/// Which timekeeping sub-tabs the current role may see.
List<TimekeepingTab> timekeepingTabsForRole(String role) {
  if (canViewPayrollReports(role)) {
    return [
      TimekeepingTab.kiosk,
      TimekeepingTab.attendance,
      TimekeepingTab.timesheet,
      TimekeepingTab.timeReports,
    ];
  }
  if (canManageTimekeeping(role)) {
    return [
      TimekeepingTab.kiosk,
      TimekeepingTab.attendance,
      TimekeepingTab.timesheet,
    ];
  }
  return [TimekeepingTab.kiosk];
}

String timekeepingTabLabel(TimekeepingTab tab) {
  return switch (tab) {
    TimekeepingTab.kiosk => 'Kiosk',
    TimekeepingTab.attendance => 'Attendance',
    TimekeepingTab.timesheet => 'Timesheet',
    TimekeepingTab.timeReports => 'Time Reports',
  };
}

IconData timekeepingTabIcon(TimekeepingTab tab) {
  return switch (tab) {
    TimekeepingTab.kiosk => Icons.tablet_mac_outlined,
    TimekeepingTab.attendance => Icons.edit_calendar_outlined,
    TimekeepingTab.timesheet => Icons.grid_on_outlined,
    TimekeepingTab.timeReports => Icons.summarize_outlined,
  };
}

final timekeepingTabsProvider = Provider<List<TimekeepingTab>>((ref) {
  final role = ref.watch(authNotifierProvider).employeeRole;
  return timekeepingTabsForRole(role);
});
