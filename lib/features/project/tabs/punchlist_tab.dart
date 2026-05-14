import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/punchlist_repository.dart';
import '../../../models/employee.dart';
import '../../../models/project.dart';
import '../../../models/punchlist_item.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/data_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/punchlist_form_dialog.dart';

class PunchlistTab extends ConsumerStatefulWidget {
  const PunchlistTab({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<PunchlistTab> createState() => _PunchlistTabState();
}

class _PunchlistTabState extends ConsumerState<PunchlistTab> {
  String _query = '';
  String _status = 'All';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(punchlistByProjectProvider(widget.project.id));
    final employeesAsync = ref.watch(allEmployeesProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () =>
            ref.invalidate(punchlistByProjectProvider(widget.project.id)),
      ),
      data: (items) {
        final employees = employeesAsync.valueOrNull ?? const <Employee>[];
        Iterable<PunchlistItem> filtered = items;
        if (_status != 'All') {
          filtered = filtered.where((i) => i.status == _status);
        }
        if (_query.isNotEmpty) {
          final q = _query.toLowerCase();
          filtered = filtered.where(
            (i) =>
                i.title.toLowerCase().contains(q) ||
                i.location.toLowerCase().contains(q) ||
                i.assignedTo.toLowerCase().contains(q),
          );
        }
        final list = filtered.toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Row(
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
                      ),
                      SizedBox(
                        width: 260,
                        child: TextField(
                          decoration: const InputDecoration(
                            hintText: 'Search title, location, assignee…',
                            prefixIcon: Icon(Icons.search, size: 18),
                            isDense: true,
                          ),
                          onChanged: (v) => setState(() => _query = v.trim()),
                        ),
                      ),
                      DropdownButton<String>(
                        value: _status,
                        items: const [
                          DropdownMenuItem(value: 'All', child: Text('All')),
                          DropdownMenuItem(value: 'Open', child: Text('Open')),
                          DropdownMenuItem(
                            value: 'In Progress',
                            child: Text('In Progress'),
                          ),
                          DropdownMenuItem(
                            value: 'Complete',
                            child: Text('Complete'),
                          ),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? 'All'),
                      ),
                      FilledButton.icon(
                        onPressed: () => _createItem(context, employees),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('New Item'),
                      ),
                      Text(
                        '${list.length} of ${items.length}',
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
              if (list.isEmpty)
                const EmptyState(
                  icon: Icons.playlist_add_check_circle_outlined,
                  title: 'No punchlist items match your filters',
                )
              else
                DataCard(
                  title: 'Items',
                  icon: Icons.playlist_add_check_circle_outlined,
                  trailing: Text(
                    '${list.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _Row(
                          item: list[i],
                          onTap: () =>
                              _openDetails(context, list[i], employees),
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
  }

  Future<void> _createItem(
    BuildContext context,
    List<Employee> employees,
  ) async {
    final auth = ref.read(authNotifierProvider);
    final input = await PunchlistFormDialog.show(
      context,
      projectId: widget.project.id,
      employees: employees,
      defaultCreatedById: auth.employeeId,
    );
    if (input == null) return;
    await ref.read(punchlistRepositoryProvider).create(input);
    ref.invalidate(punchlistByProjectProvider(widget.project.id));
    ref.invalidate(allPunchlistProvider);
  }

  Future<void> _openDetails(
    BuildContext context,
    PunchlistItem item,
    List<Employee> employees,
  ) async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.title.isEmpty ? '(untitled)' : item.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _d('Status', item.status),
            _d('Priority', item.priority),
            _d('Assigned To', item.assignedTo),
            _d('Location', item.location),
            _d('Due Date', item.dueDate),
            _d('Completed Date', item.completedDate),
            _d('Description', item.description),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: const Text('Delete'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'edit'),
            child: const Text('Edit'),
          ),
        ],
      ),
    );
    if (action == 'edit') {
      if (!context.mounted) return;
      final auth = ref.read(authNotifierProvider);
      final input = await PunchlistFormDialog.show(
        context,
        projectId: widget.project.id,
        employees: employees,
        initial: item,
        defaultCreatedById: auth.employeeId,
      );
      if (input == null) return;
      await ref.read(punchlistRepositoryProvider).update(item.id, input);
      ref.invalidate(punchlistByProjectProvider(widget.project.id));
      ref.invalidate(allPunchlistProvider);
    } else if (action == 'delete') {
      await ref.read(punchlistRepositoryProvider).delete(item.id);
      ref.invalidate(punchlistByProjectProvider(widget.project.id));
      ref.invalidate(allPunchlistProvider);
    }
  }

  Widget _d(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
        children: [
          TextSpan(
            text: '$k: ',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          TextSpan(text: v.isEmpty ? '—' : v),
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.onTap});
  final PunchlistItem item;
  final VoidCallback onTap;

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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title.isEmpty ? '(untitled)' : item.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TagChip(
                        text: item.priority.isEmpty
                            ? 'Priority'
                            : item.priority,
                        color: _priority(item.priority),
                      ),
                      const SizedBox(width: 6),
                      TagChip(
                        text: item.status.isEmpty ? 'Status' : item.status,
                        color: _status(item.status),
                      ),
                    ],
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
            Text(
              item.dueDate.isEmpty ? 'No due' : item.dueDate,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  static Color _status(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return AppColors.statusPending;
      case 'in progress':
        return AppColors.navy;
      case 'complete':
        return AppColors.statusActive;
      default:
        return AppColors.textSecondary;
    }
  }

  static Color _priority(String p) {
    switch (p.toLowerCase()) {
      case 'high':
        return Colors.red.shade700;
      case 'medium':
        return AppColors.statusPending;
      case 'low':
        return AppColors.statusInactive;
      default:
        return AppColors.textSecondary;
    }
  }
}
