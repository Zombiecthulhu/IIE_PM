import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/change_order.dart';
import '../project/widgets/data_card.dart';

final _money = NumberFormat.currency(symbol: r'$', decimalDigits: 2);

/// Formats a cost impact with a leading sign so negatives/credits read clearly.
String coMoney(num value) => _money.format(value);

String coMoneySigned(num value) {
  if (value > 0) return '+${_money.format(value)}';
  return _money.format(value);
}

Color changeOrderStatusColor(ChangeOrderStatus s) {
  switch (s) {
    case ChangeOrderStatus.draft:
      return AppColors.statusInactive;
    case ChangeOrderStatus.submitted:
      return AppColors.statusPending;
    case ChangeOrderStatus.approved:
      return AppColors.statusActive;
    case ChangeOrderStatus.rejected:
      return Colors.red.shade700;
    case ChangeOrderStatus.voided:
      return AppColors.textSecondary;
  }
}

/// Status pill reused across the log, project tab, and detail page.
class ChangeOrderStatusChip extends StatelessWidget {
  const ChangeOrderStatusChip({super.key, required this.status});

  final ChangeOrderStatus status;

  @override
  Widget build(BuildContext context) {
    return TagChip(
      text: changeOrderStatusLabel(status),
      color: changeOrderStatusColor(status),
    );
  }
}
