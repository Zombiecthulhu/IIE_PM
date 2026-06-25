import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cross-project module pages reachable from the top-nav Menu.
///
/// When `activeModuleProvider` is non-null, the AppShell renders the
/// corresponding module page instead of the dashboard or the project workspace.
enum AppModule {
  allProjects('All Projects', Icons.work_outline),
  directory('Directory', Icons.perm_contact_calendar_outlined),
  punchlist('Punchlist', Icons.playlist_add_check_circle_outlined),
  changeOrders('Change Order Log', Icons.published_with_changes_outlined),
  timekeeping('Timekeeping', Icons.fact_check_outlined),
  timeCards('Time Cards', Icons.access_time),
  dailyLogs('Daily Logs', Icons.event_note_outlined),
  calendar('Calendar', Icons.calendar_month_outlined),
  filesPhotos('Files & Photos', Icons.photo_library_outlined),
  users('Users', Icons.group_outlined),
  fleet('Fleet', Icons.local_shipping_outlined),
  settings('Settings', Icons.settings_outlined);

  const AppModule(this.label, this.icon);
  final String label;
  final IconData icon;
}

final activeModuleProvider = StateProvider<AppModule?>((ref) => null);
