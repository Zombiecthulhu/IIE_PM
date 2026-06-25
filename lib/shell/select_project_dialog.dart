import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/layout_breakpoints.dart';
import '../core/theme/app_theme.dart';
import '../models/project.dart';
import '../state/active_module_provider.dart';
import '../state/active_project_provider.dart';
import '../state/active_tab_provider.dart';
import '../state/projects_provider.dart';

/// Modal listing projects from Baserow with search, sort, and status filter.
class SelectProjectDialog extends ConsumerStatefulWidget {
  const SelectProjectDialog({
    super.key,
    this.returnSelection = false,
    this.initialStatus,
  });

  /// When true, tapping a project pops it back to the caller instead of
  /// switching the app's active project/navigation.
  final bool returnSelection;

  /// Optional status (matched case-insensitively, contains) preselected on open.
  final String? initialStatus;

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const SelectProjectDialog(),
    );
  }

  /// Opens the picker in value-returning mode; resolves to the chosen project
  /// (or null if dismissed). Defaults the status filter to Active.
  static Future<Project?> pick(
    BuildContext context, {
    String? initialStatus = 'Active',
  }) {
    return showDialog<Project>(
      context: context,
      barrierDismissible: true,
      builder: (_) => SelectProjectDialog(
        returnSelection: true,
        initialStatus: initialStatus,
      ),
    );
  }

  @override
  ConsumerState<SelectProjectDialog> createState() =>
      _SelectProjectDialogState();
}

enum _SortMode {
  jobNumberAsc('Job # ↑'),
  jobNumberDesc('Job # ↓'),
  nameAsc('Name A→Z'),
  clientAsc('Client A→Z'),
  startNewest('Newest start'),
  startOldest('Oldest start');

  const _SortMode(this.label);
  final String label;
}

class _SelectProjectDialogState extends ConsumerState<SelectProjectDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _SortMode _sort = _SortMode.jobNumberAsc;
  String? _statusFilter;
  bool _statusInit = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(projectsProvider);
    final size = MediaQuery.sizeOf(context);
    final maxH = (size.height - 32).clamp(320.0, 680.0);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      insetPadding: AppBreakpoints.dialogInsets(context),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppBreakpoints.dialogMaxWidth(context).clamp(280.0, 760.0),
          maxHeight: maxH,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            _Header(onClose: () => Navigator.of(context).pop()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText:
                      'Search by job #, name, client, PM, city, or status…',
                  prefixIcon: Icon(Icons.search, size: 18),
                ),
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
              ),
            ),
            async.when(
              data: (projects) {
                final statuses = <String>{
                  for (final p in projects)
                    if (p.status.isNotEmpty) p.status,
                }.toList()
                  ..sort();
                if (!_statusInit) {
                  _statusInit = true;
                  final want = widget.initialStatus?.toLowerCase();
                  if (want != null && want.isNotEmpty) {
                    final match = statuses.firstWhere(
                      (s) => s.toLowerCase().contains(want),
                      orElse: () => '',
                    );
                    if (match.isNotEmpty) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() => _statusFilter = match);
                      });
                    }
                  }
                }
                return _Toolbar(
                  sort: _sort,
                  onSort: (s) => setState(() => _sort = s),
                  statuses: statuses,
                  selectedStatus: _statusFilter,
                  onStatus: (s) => setState(() => _statusFilter = s),
                  totalCount: projects.length,
                  shownCount:
                      _filterAndSort(projects).length,
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const Divider(height: 1),
            Expanded(
              child: async.when(
                data: (projects) => _List(
                  projects: _filterAndSort(projects),
                  onTap: _onTap,
                ),
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) => _ErrorState(
                  error: e,
                  onRetry: () => ref.invalidate(projectsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Project> _filterAndSort(List<Project> all) {
    Iterable<Project> out = all;
    if (_statusFilter != null) {
      out = out.where((p) => p.status == _statusFilter);
    }
    if (_query.isNotEmpty) {
      out = out.where((p) {
        return p.name.toLowerCase().contains(_query) ||
            p.projectNumber.toLowerCase().contains(_query) ||
            p.clientDisplay.toLowerCase().contains(_query) ||
            p.pmDisplay.toLowerCase().contains(_query) ||
            p.city.toLowerCase().contains(_query) ||
            p.status.toLowerCase().contains(_query);
      });
    }
    final list = out.toList();
    switch (_sort) {
      case _SortMode.jobNumberAsc:
        list.sort(Project.compareByJobNumberThenName);
      case _SortMode.jobNumberDesc:
        list.sort(
            (a, b) => Project.compareByJobNumberThenName(b, a));
      case _SortMode.nameAsc:
        list.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _SortMode.clientAsc:
        list.sort((a, b) {
          final c = a.clientDisplay
              .toLowerCase()
              .compareTo(b.clientDisplay.toLowerCase());
          if (c != 0) return c;
          return Project.compareByJobNumberThenName(a, b);
        });
      case _SortMode.startNewest:
        list.sort((a, b) => b.startDate.compareTo(a.startDate));
      case _SortMode.startOldest:
        list.sort((a, b) => a.startDate.compareTo(b.startDate));
    }
    return list;
  }

  void _onTap(Project p) {
    if (widget.returnSelection) {
      Navigator.of(context).pop(p);
      return;
    }
    ref.read(activeModuleProvider.notifier).state = null;
    ref.read(activeProjectProvider.notifier).state = p;
    ref.read(activeTabProvider.notifier).state = ProjectTab.summary;
    Navigator.of(context).pop();
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.folder_special_outlined,
              color: AppColors.textOnNavy, size: 18),
          const SizedBox(width: 8),
          const Text(
            'Select Project',
            style: TextStyle(
              color: AppColors.textOnNavy,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close, color: AppColors.textOnNavy, size: 18),
            onPressed: onClose,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.sort,
    required this.onSort,
    required this.statuses,
    required this.selectedStatus,
    required this.onStatus,
    required this.totalCount,
    required this.shownCount,
  });

  final _SortMode sort;
  final ValueChanged<_SortMode> onSort;
  final List<String> statuses;
  final String? selectedStatus;
  final ValueChanged<String?> onStatus;
  final int totalCount;
  final int shownCount;

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPhone(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow) ...[
            Row(
              children: [
                const Icon(Icons.sort,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                const Text('Sort:',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 6),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<_SortMode>(
                      value: sort,
                      isDense: true,
                      isExpanded: true,
                      borderRadius: BorderRadius.circular(6),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.navy,
                      ),
                      icon: const Icon(Icons.expand_more,
                          size: 16, color: AppColors.navy),
                      items: [
                        for (final m in _SortMode.values)
                          DropdownMenuItem(value: m, child: Text(m.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) onSort(v);
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                shownCount == totalCount
                    ? '$totalCount projects'
                    : '$shownCount of $totalCount',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else
            Row(
              children: [
                const Icon(Icons.sort,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                const Text('Sort:',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 6),
                DropdownButtonHideUnderline(
                  child: DropdownButton<_SortMode>(
                    value: sort,
                    isDense: true,
                    borderRadius: BorderRadius.circular(6),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                    icon: const Icon(Icons.expand_more,
                        size: 16, color: AppColors.navy),
                    items: [
                      for (final m in _SortMode.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) onSort(v);
                    },
                  ),
                ),
                const Spacer(),
                Text(
                  shownCount == totalCount
                      ? '$totalCount projects'
                      : '$shownCount of $totalCount',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          if (statuses.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 28,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _StatusPill(
                    label: 'All',
                    active: selectedStatus == null,
                    onTap: () => onStatus(null),
                  ),
                  for (final s in statuses) ...[
                    const SizedBox(width: 6),
                    _StatusPill(
                      label: s,
                      active: s == selectedStatus,
                      onTap: () =>
                          onStatus(s == selectedStatus ? null : s),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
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
            color: active ? AppColors.navy : AppColors.border,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.projects, required this.onTap});
  final List<Project> projects;
  final void Function(Project) onTap;

  @override
  Widget build(BuildContext context) {
    if (projects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No projects match your filter or search.'),
        ),
      );
    }
    return ListView.separated(
      itemCount: projects.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) => _ProjectRow(
        project: projects[i],
        onTap: () => onTap(projects[i]),
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project, required this.onTap});
  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPhone(MediaQuery.sizeOf(context).width);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: narrow ? 12 : 16,
          vertical: 10,
        ),
        child: narrow ? _narrowLayout() : _wideLayout(),
      ),
    );
  }

  Widget _wideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _jobNumberBox(width: 96),
        const SizedBox(width: 14),
        Expanded(child: _titleBlock()),
        const SizedBox(width: 8),
        if (project.status.isNotEmpty) _statusChip(),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right,
            size: 18, color: AppColors.textSecondary),
      ],
    );
  }

  Widget _narrowLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _jobNumberBox(width: 72),
            const SizedBox(width: 10),
            Expanded(child: _titleBlock()),
            const Icon(Icons.chevron_right,
                size: 18, color: AppColors.textSecondary),
          ],
        ),
        if (project.status.isNotEmpty) ...[
          const SizedBox(height: 6),
          Align(alignment: Alignment.centerLeft, child: _statusChip()),
        ],
      ],
    );
  }

  Widget _jobNumberBox({required double width}) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.navy.withValues(alpha: 0.2)),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          project.projectNumber.isEmpty ? '—' : project.projectNumber,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: AppColors.navy,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }

  Widget _titleBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          project.name.isEmpty ? '(no name)' : project.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${project.clientDisplay}   ·   PM: ${project.pmDisplay}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _statusChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: _statusColor(project.status).withValues(alpha: 0.12),
        border: Border.all(
            color: _statusColor(project.status).withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        project.status,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: _statusColor(project.status),
          fontWeight: FontWeight.w700,
          fontSize: 10.5,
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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off,
                color: AppColors.textSecondary, size: 36),
            const SizedBox(height: 8),
            const Text(
              'Could not reach Baserow.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
