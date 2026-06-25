import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout_breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../state/active_project_provider.dart';
import '../../state/active_tab_provider.dart';
import '../../state/project_tab_permissions.dart';
import 'project_sidebar.dart';
import 'project_workspace_scaffold_key.dart';
import 'tabs/change_orders_tab.dart';
import 'tabs/contacts_tab.dart';
import 'tabs/details_tab.dart';
import 'tabs/documents_tab.dart';
import 'tabs/files_photos_tab.dart';
import 'tabs/financial_tab.dart';
import 'tabs/punchlist_tab.dart';
import 'tabs/reports_tab.dart';
import 'tabs/schedule_of_values_tab.dart';
import 'tabs/schedule_tab.dart';
import 'tabs/summary_tab.dart';
import 'tabs/time_tab.dart';
import 'tabs/tools_tab.dart';

/// Project workspace: persistent left sidebar + content area that swaps
/// between the tab widgets. On narrow viewports the sidebar moves into a
/// [Drawer] on narrow viewports.
class ProjectPage extends ConsumerWidget {
  const ProjectPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(activeProjectProvider);
    final tab = ref.watch(activeTabProvider);
    final allowedTabs = ref.watch(allowedProjectTabsProvider);
    final effectiveTab = allowedTabs.contains(tab) ? tab : ProjectTab.summary;

    if (effectiveTab != tab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(activeTabProvider) == tab) {
          ref.read(activeTabProvider.notifier).state = effectiveTab;
        }
      });
    }

    if (project == null) return const SizedBox.shrink();

    final body = switch (effectiveTab) {
      ProjectTab.summary => SummaryTab(project: project),
      ProjectTab.details => DetailsTab(project: project),
      ProjectTab.financial => FinancialTab(project: project),
      ProjectTab.scheduleOfValues => ScheduleOfValuesTab(project: project),
      ProjectTab.changeOrders => ChangeOrdersTab(project: project),
      ProjectTab.documents => DocumentsTab(project: project),
      ProjectTab.time => TimeTab(project: project),
      ProjectTab.filesPhotos => FilesPhotosTab(project: project),
      ProjectTab.contacts => ContactsTab(project: project),
      ProjectTab.punchlist => PunchlistTab(project: project),
      ProjectTab.schedule => ScheduleTab(project: project),
      ProjectTab.reports => ReportsTab(project: project),
      ProjectTab.tools => ToolsTab(project: project),
    };

    return LayoutBuilder(
      builder: (context, c) {
        final narrow = AppBreakpoints.showProjectDrawer(c.maxWidth);
        if (narrow) {
          final drawerWidth = c.maxWidth * 0.85;
          return Scaffold(
            key: projectWorkspaceScaffoldKey,
            drawer: Drawer(
              width: drawerWidth.clamp(220.0, 320.0),
              child: SafeArea(
                child: ProjectSidebar(
                  onAfterTabSelect: () {
                    final nav = Navigator.of(context);
                    if (nav.canPop()) nav.pop();
                  },
                ),
              ),
            ),
            body: ColoredBox(
              color: AppColors.background,
              child: body,
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ProjectSidebar(),
            Expanded(
              child: Container(color: AppColors.background, child: body),
            ),
          ],
        );
      },
    );
  }
}
