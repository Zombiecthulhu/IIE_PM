import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/change_order.dart';
import '../../../models/project.dart';
import '../../../state/change_order_permissions.dart';
import '../../../state/change_orders_providers.dart';
import '../../change_orders/change_order_detail_page.dart';
import '../../change_orders/change_order_list_tile.dart';
import '../../change_orders/change_order_ui.dart';
import '../widgets/data_card.dart';
import '../widgets/empty_state.dart';

/// Per-project Change Orders tab: contract roll-up + list of change orders.
class ChangeOrdersTab extends ConsumerWidget {
  const ChangeOrdersTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(changeOrdersForProjectProvider(project.id));
    final canManage = ref.watch(canManageChangeOrdersProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () =>
            ref.invalidate(changeOrdersForProjectProvider(project.id)),
      ),
      data: (orders) {
        final original = num.tryParse(project.contractAmount) ?? 0;
        final rollup = contractRollup(orders, originalContract: original);
        final sorted = [...orders]
          ..sort((a, b) => b.number.compareTo(a.number));

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _summaryCard(context, ref, canManage, rollup),
              const SizedBox(height: 12),
              if (sorted.isEmpty)
                EmptyState(
                  icon: Icons.published_with_changes_outlined,
                  title: 'No change orders yet',
                  subtitle: canManage
                      ? 'Create the first change order for this project.'
                      : null,
                )
              else
                DataCard(
                  title: 'Change orders',
                  icon: Icons.published_with_changes_outlined,
                  trailing: Text(
                    '${sorted.length}',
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
                          onTap: () => _open(context, sorted[i]),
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

  Widget _summaryCard(
    BuildContext context,
    WidgetRef ref,
    bool canManage,
    ContractRollup rollup,
  ) {
    return DataCard(
      title: 'Contract summary',
      icon: Icons.attach_money,
      trailing: canManage
          ? FilledButton.icon(
              onPressed: () => _open(context, null),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New change order'),
            )
          : null,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _Metric(label: 'Original contract', value: coMoney(rollup.originalContract)),
          _Metric(
            label: 'Approved COs (${rollup.approvedCount})',
            value: coMoneySigned(rollup.approvedTotal),
            color: AppColors.statusActive,
          ),
          _Metric(
            label: 'Revised contract',
            value: coMoney(rollup.revisedContract),
            color: AppColors.navy,
          ),
          _Metric(
            label: 'Pending (${rollup.pendingCount})',
            value: coMoneySigned(rollup.pendingTotal),
            color: AppColors.statusPending,
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, ChangeOrder? existing) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeOrderDetailPage(
          projectId: project.id,
          projectLabel:
              '${project.projectNumber.isEmpty ? '—' : project.projectNumber}  ·  ${project.name}',
          existing: existing,
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (color ?? AppColors.textSecondary).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: color ?? AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
