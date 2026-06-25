import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/change_order.dart';
import '../../models/project.dart';
import '../../state/change_orders_providers.dart';
import '../../state/cross_project_providers.dart';
import '../change_orders/change_order_detail_page.dart';
import '../change_orders/change_order_export.dart';
import '../change_orders/change_order_list_tile.dart';
import '../change_orders/change_order_ui.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

/// Cross-project Change Order Log: filters, KPIs, grouped list, CSV/PDF export.
class ChangeOrdersModulePage extends ConsumerStatefulWidget {
  const ChangeOrdersModulePage({super.key});

  @override
  ConsumerState<ChangeOrdersModulePage> createState() =>
      _ChangeOrdersModulePageState();
}

class _ChangeOrdersModulePageState
    extends ConsumerState<ChangeOrdersModulePage> {
  String _query = '';
  String _status = 'All';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allChangeOrdersProvider);
    final byId =
        ref.watch(projectByIdProvider).valueOrNull ?? const <int, Project>{};

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allChangeOrdersProvider),
      ),
      data: (orders) {
        Iterable<ChangeOrder> filtered = orders;
        if (_status != 'All') {
          filtered = filtered.where(
            (o) => changeOrderStatusLabel(o.status) == _status,
          );
        }
        if (_query.isNotEmpty) {
          final q = _query.toLowerCase();
          filtered = filtered.where(
            (o) =>
                o.number.toLowerCase().contains(q) ||
                o.title.toLowerCase().contains(q),
          );
        }
        final list = filtered.toList();
        final rollup = contractRollup(list);

        final grouped = <int, List<ChangeOrder>>{};
        for (final o in list) {
          grouped.putIfAbsent(o.projectId, () => []).add(o);
        }
        final projectIds = grouped.keys.toList()
          ..sort((a, b) {
            final ap = byId[a];
            final bp = byId[b];
            if (ap == null || bp == null) return a.compareTo(b);
            return Project.compareByJobNumberThenName(ap, bp);
          });

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _filterCard(list, orders.length, byId),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  KpiTile(
                    label: 'Change orders',
                    value: '${list.length}',
                    icon: Icons.published_with_changes_outlined,
                  ),
                  KpiTile(
                    label: 'Approved value (${rollup.approvedCount})',
                    value: coMoney(rollup.approvedTotal),
                    icon: Icons.check_circle_outline,
                    color: AppColors.statusActive,
                  ),
                  KpiTile(
                    label: 'Pending value (${rollup.pendingCount})',
                    value: coMoney(rollup.pendingTotal),
                    icon: Icons.hourglass_empty,
                    color: AppColors.statusPending,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (projectIds.isEmpty)
                const EmptyState(
                  icon: Icons.published_with_changes_outlined,
                  title: 'No change orders match your filters',
                )
              else
                for (final pid in projectIds) ...[
                  _projectGroup(byId[pid], grouped[pid]!),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
      },
    );
  }

  Widget _filterCard(
    List<ChangeOrder> filtered,
    int total,
    Map<int, Project> byId,
  ) {
    return Card(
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
                Icon(Icons.published_with_changes_outlined,
                    size: 16, color: AppColors.navy),
                SizedBox(width: 8),
                Text(
                  'Change Order Log',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ],
            ),
            SizedBox(
              width: 260,
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search number or title…',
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
                DropdownMenuItem(value: 'Draft', child: Text('Draft')),
                DropdownMenuItem(value: 'Submitted', child: Text('Submitted')),
                DropdownMenuItem(value: 'Approved', child: Text('Approved')),
                DropdownMenuItem(value: 'Rejected', child: Text('Rejected')),
                DropdownMenuItem(value: 'Void', child: Text('Void')),
              ],
              onChanged: (v) => setState(() => _status = v ?? 'All'),
            ),
            OutlinedButton.icon(
              onPressed: filtered.isEmpty
                  ? null
                  : () async {
                      final csv = changeOrdersToCsv(
                        changeOrderCsvData(filtered, byId),
                      );
                      if (!context.mounted) return;
                      await showChangeOrderCsvDialog(context, csv);
                    },
              icon: const Icon(Icons.table_chart, size: 16),
              label: const Text('CSV'),
            ),
            OutlinedButton.icon(
              onPressed: filtered.isEmpty
                  ? null
                  : () {
                      final rollup = contractRollup(filtered);
                      printChangeOrdersPdf(
                        orders: filtered,
                        byId: byId,
                        approvedTotal: rollup.approvedTotal,
                        pendingTotal: rollup.pendingTotal,
                      );
                    },
              icon: const Icon(Icons.print, size: 16),
              label: const Text('PDF'),
            ),
            Text(
              '${filtered.length} of $total',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectGroup(Project? project, List<ChangeOrder> orders) {
    final sorted = [...orders]..sort((a, b) => b.number.compareTo(a.number));
    final title = project == null
        ? 'Unknown Project'
        : '${project.projectNumber.isEmpty ? '—' : project.projectNumber}  ·  ${project.name}';
    return DataCard(
      title: title,
      icon: Icons.work_outline,
      trailing: Text(
        '${orders.length}',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ChangeOrderListTile(
              order: sorted[i],
              onTap: project == null
                  ? () {}
                  : () => _open(project, sorted[i]),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _open(Project project, ChangeOrder order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeOrderDetailPage(
          projectId: project.id,
          projectLabel:
              '${project.projectNumber.isEmpty ? '—' : project.projectNumber}  ·  ${project.name}',
          existing: order,
        ),
      ),
    );
  }
}
