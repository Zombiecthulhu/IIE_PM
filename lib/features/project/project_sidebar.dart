import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../state/active_project_provider.dart';
import '../../state/active_tab_provider.dart';
import '../../state/project_tab_permissions.dart';

/// Left vertical nav for the Project Page.
///
/// Stays mounted; only the row content changes when a tab is tapped. Clicking
/// the back button at the top clears the active project and returns the user
/// to the dashboard.
class ProjectSidebar extends ConsumerWidget {
  const ProjectSidebar({super.key, this.onAfterTabSelect});

  /// Called after a tab change or back-to-dashboard (e.g. to close a [Drawer]).
  final VoidCallback? onAfterTabSelect;

  static const double width = 220;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeTabProvider);
    final project = ref.watch(activeProjectProvider);
    final allowedTabs = ref.watch(allowedProjectTabsProvider);

    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BackToDashboard(
            onPressed: () {
              ref.read(activeProjectProvider.notifier).state = null;
              ref.read(activeTabProvider.notifier).state = ProjectTab.summary;
              onAfterTabSelect?.call();
            },
          ),
          if (project != null)
            _ActiveProjectBadge(
              projectNumber: project.projectNumber,
              projectName: project.name,
              status: project.status,
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final tab in ProjectTab.values)
                  if (allowedTabs.contains(tab))
                  _SidebarItem(
                    tab: tab,
                    selected: tab == active,
                    onTap: () {
                      ref.read(activeTabProvider.notifier).state = tab;
                      onAfterTabSelect?.call();
                    },
                  ),
              ],
            ),
          ),
          const _SidebarFooter(),
        ],
      ),
    );
  }
}

class _BackToDashboard extends StatelessWidget {
  const _BackToDashboard({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.arrow_back,
                    size: 14, color: AppColors.navy),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Back to Dashboard',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveProjectBadge extends StatelessWidget {
  const _ActiveProjectBadge({
    required this.projectNumber,
    required this.projectName,
    required this.status,
  });

  final String projectNumber;
  final String projectName;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'JOB #',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.textSecondary.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              projectNumber.isEmpty ? '—' : projectNumber,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppColors.navy,
                letterSpacing: 0.4,
                height: 1.05,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            projectName.isEmpty ? '(no name)' : projectName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          if (status.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.statusActive.withValues(alpha: 0.12),
                border: Border.all(
                    color: AppColors.statusActive.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                status,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.statusActive,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SidebarFooter extends StatelessWidget {
  const _SidebarFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 12, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text('v${AppConstants.appVersion}',
              style: TextStyle(
                  fontSize: 10, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final ProjectTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.navy.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: selected ? AppColors.navy : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(
                tab.icon,
                size: 16,
                color: selected ? AppColors.navy : AppColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tab.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppColors.navy
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
