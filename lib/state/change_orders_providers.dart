import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/change_order_audit_repository.dart';
import '../data/change_order_line_items_repository.dart';
import '../data/change_orders_repository.dart';
import '../models/change_order.dart';
import '../models/change_order_audit_log.dart';
import '../models/change_order_line_item.dart';

/// All change orders across every project (Change Order Log module).
final allChangeOrdersProvider = FutureProvider<List<ChangeOrder>>((ref) {
  return ref.watch(changeOrdersRepositoryProvider).fetchAll();
});

/// Change orders for a single project (project tab).
final changeOrdersForProjectProvider =
    FutureProvider.family<List<ChangeOrder>, int>((ref, projectId) {
  return ref.watch(changeOrdersRepositoryProvider).fetchByProject(projectId);
});

/// Saved line items for a change order.
final changeOrderLineItemsProvider =
    FutureProvider.family<List<ChangeOrderLineItem>, int>((ref, changeOrderId) {
  return ref
      .watch(changeOrderLineItemsRepositoryProvider)
      .fetchByChangeOrder(changeOrderId);
});

/// Audit history for a change order.
final changeOrderAuditProvider =
    FutureProvider.family<List<ChangeOrderAuditEntry>, int>((ref, changeOrderId) {
  return ref
      .watch(changeOrderAuditRepositoryProvider)
      .fetchForChangeOrder(changeOrderId);
});

/// Contract roll-up for one project's change orders.
class ContractRollup {
  const ContractRollup({
    required this.originalContract,
    required this.approvedTotal,
    required this.pendingTotal,
    required this.approvedCount,
    required this.pendingCount,
  });

  final num originalContract;
  final num approvedTotal;
  final num pendingTotal;
  final int approvedCount;
  final int pendingCount;

  num get revisedContract => originalContract + approvedTotal;
}

/// Pure roll-up used by the project tab and log (also unit-tested).
ContractRollup contractRollup(
  Iterable<ChangeOrder> orders, {
  num originalContract = 0,
}) {
  num approved = 0;
  num pending = 0;
  var approvedCount = 0;
  var pendingCount = 0;
  for (final o in orders) {
    if (o.status == ChangeOrderStatus.approved) {
      approved += o.costImpact;
      approvedCount++;
    } else if (o.isPending) {
      pending += o.costImpact;
      pendingCount++;
    }
  }
  return ContractRollup(
    originalContract: originalContract,
    approvedTotal: approved,
    pendingTotal: pending,
    approvedCount: approvedCount,
    pendingCount: pendingCount,
  );
}
