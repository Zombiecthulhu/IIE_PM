import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout_breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../models/project.dart';
import '../../state/active_tab_provider.dart';
import '../../state/navigate_to_project.dart';
import '../../state/projects_provider.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

/// Cross-project table view. Reusable column logic so future drillable views
/// (e.g. by client) can render the same row.
class AllProjectsPage extends ConsumerStatefulWidget {
  const AllProjectsPage({super.key});

  @override
  ConsumerState<AllProjectsPage> createState() => _AllProjectsPageState();
}

class _AllProjectsPageState extends ConsumerState<AllProjectsPage> {
  String _query = '';
  String? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(projectsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(projectsProvider),
      ),
      data: (all) {
        final statuses = <String>{
          for (final p in all)
            if (p.status.isNotEmpty) p.status,
        }.toList()
          ..sort();

        Iterable<Project> filtered = all;
        if (_statusFilter != null) {
          filtered = filtered.where((p) => p.status == _statusFilter);
        }
        if (_query.isNotEmpty) {
          filtered = filtered.where((p) =>
              p.projectNumber.toLowerCase().contains(_query) ||
              p.name.toLowerCase().contains(_query) ||
              p.clientDisplay.toLowerCase().contains(_query) ||
              p.pmDisplay.toLowerCase().contains(_query));
        }
        final list = filtered.toList();

        return LayoutBuilder(
          builder: (context, constraints) {
            final phone = AppBreakpoints.isPhone(constraints.maxWidth);
            final hPad = AppBreakpoints.pageHorizontalPadding(constraints.maxWidth);
            return SingleChildScrollView(
              padding: EdgeInsets.all(hPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Toolbar(
                    statuses: statuses,
                    selectedStatus: _statusFilter,
                    onStatus: (s) => setState(() => _statusFilter = s),
                    query: _query,
                    onQuery: (v) =>
                        setState(() => _query = v.trim().toLowerCase()),
                    shown: list.length,
                    total: all.length,
                  ),
                  const SizedBox(height: 12),
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.search_off_outlined,
                      title: 'No projects match your filter',
                    )
                  else if (phone)
                    Column(
                      children: [
                        for (var i = 0; i < list.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          _ProjectCard(
                            project: list[i],
                            onTap: () => navigateToProjectTab(
                              ref,
                              list[i],
                              tab: ProjectTab.summary,
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    Card(
                      child: Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: _Header(),
                          ),
                          const Divider(height: 1),
                          for (var i = 0; i < list.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _Row(
                              project: list[i],
                              onTap: () => navigateToProjectTab(
                                ref,
                                list[i],
                                tab: ProjectTab.summary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.statuses,
    required this.selectedStatus,
    required this.onStatus,
    required this.query,
    required this.onQuery,
    required this.shown,
    required this.total,
  });

  final List<String> statuses;
  final String? selectedStatus;
  final ValueChanged<String?> onStatus;
  final String query;
  final ValueChanged<String> onQuery;
  final int shown;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.work_outline,
                    size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                const Text('All Projects',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    )),
                const Spacer(),
                Text(
                  shown == total ? '$total projects' : '$shown of $total',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                hintText:
                    'Filter by job #, name, client, PM…',
                prefixIcon: Icon(Icons.search, size: 18),
                isDense: true,
              ),
              onChanged: onQuery,
            ),
            if (statuses.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Pill(
                    label: 'All',
                    active: selectedStatus == null,
                    onTap: () => onStatus(null),
                  ),
                  for (final s in statuses)
                    _Pill(
                      label: s,
                      active: s == selectedStatus,
                      onTap: () =>
                          onStatus(s == selectedStatus ? null : s),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.navy : Colors.white,
          border: Border.all(
              color: active ? AppColors.navy : AppColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(label,
            style: TextStyle(
              color: active ? Colors.white : AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            )),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 10.5,
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: const [
          SizedBox(width: 110, child: Text('JOB #', style: style)),
          Expanded(flex: 4, child: Text('PROJECT NAME', style: style)),
          Expanded(flex: 3, child: Text('CLIENT', style: style)),
          Expanded(flex: 2, child: Text('PM', style: style)),
          SizedBox(width: 110, child: Text('STATUS', style: style)),
          SizedBox(
              width: 130,
              child: Text('HOURS (ACT/BUD)',
                  textAlign: TextAlign.right, style: style)),
          SizedBox(width: 28),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap});
  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final budgetVsActual = project.budgetedHours == 0
        ? 0.0
        : (project.actualHours / project.budgetedHours)
            .clamp(0, 1)
            .toDouble();
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      project.projectNumber.isEmpty
                          ? '—'
                          : project.projectNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  if (project.status.isNotEmpty)
                    TagChip(
                      text: project.status,
                      color: _Row._statusColor(project.status),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                project.name.isEmpty ? '(no name)' : project.name,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (project.clientDisplay.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  project.clientDisplay,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (project.pmDisplay.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'PM: ${project.pmDisplay}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '${project.actualHours} / ${project.budgetedHours} hrs',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: budgetVsActual,
                        minHeight: 4,
                        backgroundColor: AppColors.background,
                        valueColor: AlwaysStoppedAnimation(
                          budgetVsActual >= 1
                              ? Colors.red.shade700
                              : AppColors.navy,
                        ),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right,
                      size: 18, color: AppColors.textSecondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.project, required this.onTap});
  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final budgetVsActual = project.budgetedHours == 0
        ? 0.0
        : (project.actualHours / project.budgetedHours)
            .clamp(0, 1)
            .toDouble();
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 110,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: AppColors.navy.withValues(alpha: 0.18)),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    project.projectNumber.isEmpty
                        ? '—'
                        : project.projectNumber,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: AppColors.navy,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: Text(
                project.name.isEmpty ? '(no name)' : project.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                project.clientDisplay,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5, color: AppColors.textPrimary),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                project.pmDisplay,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ),
            SizedBox(
              width: 110,
              child: project.status.isEmpty
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: TagChip(
                        text: project.status,
                        color: _statusColor(project.status),
                      ),
                    ),
            ),
            SizedBox(
              width: 130,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${project.actualHours} / ${project.budgetedHours}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: budgetVsActual,
                      minHeight: 4,
                      backgroundColor: AppColors.background,
                      valueColor: AlwaysStoppedAnimation(
                        budgetVsActual >= 1
                            ? Colors.red.shade700
                            : AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right,
                size: 18, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  static Color _statusColor(String s) {
    final lc = s.toLowerCase();
    if (lc.contains('active') || lc == 'open') return AppColors.statusActive;
    if (lc.contains('complete') || lc.contains('closed')) {
      return AppColors.statusComplete;
    }
    if (lc.contains('quote') ||
        lc.contains('bid') ||
        lc.contains('submittal') ||
        lc.contains('pending')) {
      return AppColors.statusPending;
    }
    return AppColors.statusInactive;
  }
}
