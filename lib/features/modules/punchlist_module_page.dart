import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout_breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../models/project.dart';
import '../../models/punchlist_item.dart';
import '../../state/active_tab_provider.dart';
import '../../state/cross_project_providers.dart';
import '../../state/navigate_to_project.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

class PunchlistModulePage extends ConsumerStatefulWidget {
  const PunchlistModulePage({super.key});

  @override
  ConsumerState<PunchlistModulePage> createState() =>
      _PunchlistModulePageState();
}

class _PunchlistModulePageState extends ConsumerState<PunchlistModulePage> {
  String _query = '';
  String _status = 'All';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allPunchlistProvider);
    final byId =
        ref.watch(projectByIdProvider).valueOrNull ?? const <int, Project>{};

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allPunchlistProvider),
      ),
      data: (rows) {
        Iterable<PunchlistItem> filtered = rows;
        if (_status != 'All') {
          filtered = filtered.where((r) => r.status == _status);
        }
        if (_query.isNotEmpty) {
          final q = _query.toLowerCase();
          filtered = filtered.where(
            (r) =>
                r.title.toLowerCase().contains(q) ||
                r.location.toLowerCase().contains(q) ||
                r.assignedTo.toLowerCase().contains(q),
          );
        }

        final grouped = <int, List<PunchlistItem>>{};
        for (final row in filtered) {
          grouped.putIfAbsent(row.projectId, () => []).add(row);
        }
        final projectIds = grouped.keys.toList()
          ..sort((a, b) {
            final ap = byId[a];
            final bp = byId[b];
            if (ap == null || bp == null) return a.compareTo(b);
            return Project.compareByJobNumberThenName(ap, bp);
          });

        return LayoutBuilder(
          builder: (context, c) {
            final phone = AppBreakpoints.isPhone(c.maxWidth);
            final pad = AppBreakpoints.pageHorizontalPadding(c.maxWidth);
            return SingleChildScrollView(
              padding: EdgeInsets.all(pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: phone
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const _PunchlistTitle(),
                                const SizedBox(height: 8),
                                TextField(
                                  decoration: const InputDecoration(
                                    hintText:
                                        'Search title, location, assignee…',
                                    prefixIcon: Icon(Icons.search, size: 18),
                                    isDense: true,
                                  ),
                                  onChanged: (v) =>
                                      setState(() => _query = v.trim()),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButton<String>(
                                        isExpanded: true,
                                        value: _status,
                                        items: const [
                                          DropdownMenuItem(
                                              value: 'All', child: Text('All')),
                                          DropdownMenuItem(
                                              value: 'Open',
                                              child: Text('Open')),
                                          DropdownMenuItem(
                                            value: 'In Progress',
                                            child: Text('In Progress'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'Complete',
                                            child: Text('Complete'),
                                          ),
                                        ],
                                        onChanged: (v) =>
                                            setState(() => _status = v ?? 'All'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${filtered.length} of ${rows.length}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const _PunchlistTitle(),
                                SizedBox(
                                  width: 280,
                                  child: TextField(
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Search title, location, assignee…',
                                      prefixIcon: Icon(Icons.search, size: 18),
                                      isDense: true,
                                    ),
                                    onChanged: (v) =>
                                        setState(() => _query = v.trim()),
                                  ),
                                ),
                                DropdownButton<String>(
                                  value: _status,
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'All', child: Text('All')),
                                    DropdownMenuItem(
                                        value: 'Open', child: Text('Open')),
                                    DropdownMenuItem(
                                      value: 'In Progress',
                                      child: Text('In Progress'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Complete',
                                      child: Text('Complete'),
                                    ),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _status = v ?? 'All'),
                                ),
                                Text(
                                  '${filtered.length} of ${rows.length}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
              const SizedBox(height: 12),
              if (projectIds.isEmpty)
                const EmptyState(
                  icon: Icons.playlist_add_check_circle_outlined,
                  title: 'No punchlist items match your filters',
                )
              else
                for (final projectId in projectIds) ...[
                  _ProjectGroupCard(
                    project: byId[projectId],
                    items: grouped[projectId]!,
                    onOpenProject: (project) => navigateToProjectTab(
                      ref,
                      project,
                      tab: ProjectTab.punchlist,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
          },
        );
      },
    );
  }
}

class _PunchlistTitle extends StatelessWidget {
  const _PunchlistTitle();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.playlist_add_check_circle_outlined,
          size: 16,
          color: AppColors.navy,
        ),
        SizedBox(width: 8),
        Text(
          'Punchlist',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

class _ProjectGroupCard extends StatelessWidget {
  const _ProjectGroupCard({
    required this.project,
    required this.items,
    required this.onOpenProject,
  });
  final Project? project;
  final List<PunchlistItem> items;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final title = project == null
        ? 'Unknown Project'
        : '${project!.projectNumber.isEmpty ? '—' : project!.projectNumber}  ·  ${project!.name}';
    return DataCard(
      title: title,
      icon: Icons.work_outline,
      trailing: Text(
        '${items.length}',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _ItemRow(
              item: items[i],
              canOpenProject: project != null,
              onTap: project == null ? null : () => onOpenProject(project!),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.canOpenProject,
    this.onTap,
  });
  final PunchlistItem item;
  final bool canOpenProject;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title.isEmpty ? '(untitled)' : item.title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.location.isEmpty ? 'No location' : item.location}  •  ${item.assignedTo.isEmpty ? 'Unassigned' : item.assignedTo}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TagChip(
              text: item.status.isEmpty ? 'Status' : item.status,
              color: item.status.toLowerCase() == 'complete'
                  ? AppColors.statusActive
                  : (item.status.toLowerCase() == 'in progress'
                        ? AppColors.navy
                        : AppColors.statusPending),
            ),
            const SizedBox(width: 6),
            Text(
              item.dueDate.isEmpty ? 'No due' : item.dueDate,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (canOpenProject) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
