import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Identifies the left-sidebar tabs on the Project Page.
enum ProjectTab {
  summary('Summary', Icons.dashboard_outlined),
  details('Details', Icons.info_outline),
  financial('Financial', Icons.attach_money),
  scheduleOfValues('Schedule of Values', Icons.list_alt_outlined),
  changeOrders('Change Orders', Icons.published_with_changes_outlined),
  documents('Documents', Icons.description_outlined),
  time('Time', Icons.schedule_outlined),
  filesPhotos('Files & Photos', Icons.photo_library_outlined),
  contacts('Contacts', Icons.contacts_outlined),
  punchlist('Punchlist', Icons.playlist_add_check_circle_outlined),
  schedule('Schedule', Icons.calendar_month_outlined),
  reports('Reports', Icons.assessment_outlined),
  tools('Tools', Icons.build_outlined);

  const ProjectTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Currently-active tab on the Project Page sidebar.
final activeTabProvider = StateProvider<ProjectTab>(
  (ref) => ProjectTab.summary,
);
