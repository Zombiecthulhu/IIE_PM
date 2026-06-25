import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/data/change_order_line_items_repository.dart';
import 'package:iie_pm/data/change_orders_repository.dart';
import 'package:iie_pm/models/change_order.dart';
import 'package:iie_pm/models/change_order_line_item.dart';
import 'package:iie_pm/state/change_order_permissions.dart';
import 'package:iie_pm/state/change_orders_providers.dart';

ChangeOrder _co(ChangeOrderStatus status, num cost) {
  return ChangeOrder(
    id: 0,
    number: 'CO-001',
    title: 't',
    projectId: 1,
    status: status,
    pricingMethod: '',
    reason: '',
    description: '',
    costImpact: cost,
    scheduleImpactDays: 0,
    dateInitiated: '',
    dateSubmitted: '',
    dateApproved: '',
    requestedById: 0,
    requestedBy: '',
    approvedById: 0,
    approvedBy: '',
    customerPo: '',
    notes: '',
    attachments: const [],
    createdOn: '',
  );
}

void main() {
  group('nextChangeOrderNumber', () {
    test('first number when none exist', () {
      expect(nextChangeOrderNumber(const []), 'CO-001');
    });

    test('increments past the highest trailing sequence', () {
      expect(
        nextChangeOrderNumber(['CO-001', 'CO-003', 'CO-002']),
        'CO-004',
      );
    });

    test('ignores unparseable entries', () {
      expect(nextChangeOrderNumber(['draft', 'CO-009']), 'CO-010');
    });
  });

  group('line item totals', () {
    test('model applies quantity, cost, and markup', () {
      const item = ChangeOrderLineItem(
        id: 1,
        name: 'n',
        changeOrderId: 1,
        type: ChangeOrderLineType.material,
        description: '',
        quantity: 2,
        unit: 'EA',
        unitCost: 100,
        markupPercent: 10,
      );
      expect(item.lineTotal, closeTo(220, 1e-9));
    });

    test('input mirrors the model math', () {
      const input = ChangeOrderLineInput(
        type: ChangeOrderLineType.labor,
        description: '',
        quantity: 3,
        unit: 'HR',
        unitCost: 50,
        markupPercent: 0,
      );
      expect(input.lineTotal, 150);
    });
  });

  group('status transitions', () {
    test('draft can submit or void', () {
      expect(
        changeOrderNextStatuses(ChangeOrderStatus.draft),
        const [ChangeOrderStatus.submitted, ChangeOrderStatus.voided],
      );
    });

    test('submitted can approve, reject, or void', () {
      expect(
        changeOrderNextStatuses(ChangeOrderStatus.submitted),
        const [
          ChangeOrderStatus.approved,
          ChangeOrderStatus.rejected,
          ChangeOrderStatus.voided,
        ],
      );
    });

    test('void is terminal', () {
      expect(changeOrderNextStatuses(ChangeOrderStatus.voided), isEmpty);
    });
  });

  group('contractRollup', () {
    test('revised contract adds only approved cost impacts', () {
      final orders = [
        _co(ChangeOrderStatus.approved, 1000),
        _co(ChangeOrderStatus.approved, 500),
        _co(ChangeOrderStatus.submitted, 300),
        _co(ChangeOrderStatus.draft, 200),
        _co(ChangeOrderStatus.rejected, 999),
        _co(ChangeOrderStatus.voided, 999),
      ];
      final r = contractRollup(orders, originalContract: 10000);
      expect(r.approvedTotal, 1500);
      expect(r.approvedCount, 2);
      expect(r.pendingTotal, 500);
      expect(r.pendingCount, 2);
      expect(r.revisedContract, 11500);
    });
  });

  group('RBAC', () {
    test('office and PM manage and approve', () {
      expect(canManageChangeOrders('Office Admin'), isTrue);
      expect(canApproveChangeOrders('Project Manager'), isTrue);
    });

    test('field roles cannot manage', () {
      expect(canManageChangeOrders('Foreman'), isFalse);
      expect(canManageChangeOrders('Journeyman'), isFalse);
    });
  });
}
