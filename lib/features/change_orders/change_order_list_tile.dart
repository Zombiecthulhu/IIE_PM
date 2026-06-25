import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/change_order.dart';
import 'change_order_ui.dart';

/// One change-order row used by the project tab and the cross-project log.
class ChangeOrderListTile extends StatelessWidget {
  const ChangeOrderListTile({
    super.key,
    required this.order,
    required this.onTap,
    this.showNumber = true,
  });

  final ChangeOrder order;
  final VoidCallback onTap;
  final bool showNumber;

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
                    showNumber
                        ? '${order.number}  ·  $_titleText'
                        : _titleText,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitle,
                    overflow: TextOverflow.ellipsis,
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
              coMoneySigned(order.costImpact),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: order.costImpact < 0
                    ? Colors.red.shade700
                    : AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            ChangeOrderStatusChip(status: order.status),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 16,
                color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  String get _titleText => order.title.isEmpty ? '(untitled)' : order.title;

  String get _subtitle {
    final parts = <String>[
      if (order.reason.isNotEmpty) order.reason,
      if (order.pricingMethod.isNotEmpty) order.pricingMethod,
      if (order.scheduleImpactDays != 0)
        '${order.scheduleImpactDays > 0 ? '+' : ''}${order.scheduleImpactDays.toInt()}d',
    ];
    return parts.isEmpty ? 'No details' : parts.join('  •  ');
  }
}
