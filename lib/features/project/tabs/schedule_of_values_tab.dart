import 'package:flutter/material.dart';

import '../../../models/project.dart';
import '../../../state/active_tab_provider.dart';
import 'placeholder_tab.dart';

/// Schedule of Values has no Baserow table yet. Renders the existing
/// PlaceholderTab as a "Coming Soon" until that table is added.
class ScheduleOfValuesTab extends StatelessWidget {
  const ScheduleOfValuesTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return PlaceholderTab(
      tab: ProjectTab.scheduleOfValues,
      project: project,
    );
  }
}
