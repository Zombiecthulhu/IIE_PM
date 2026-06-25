import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/change_order.dart';
import 'baserow_client.dart';

final changeOrdersRepositoryProvider = Provider<ChangeOrdersRepository>(
  (ref) => ChangeOrdersRepository(ref.watch(baserowClientProvider)),
);

/// Mutable fields written to Change Orders (793). All optional fields are only
/// included in the body when set, so partial updates don't clobber other cells.
class ChangeOrderInput {
  const ChangeOrderInput({
    required this.number,
    required this.title,
    required this.projectId,
    this.status,
    this.pricingMethod,
    this.reason,
    this.description,
    this.costImpact,
    this.scheduleImpactDays,
    this.dateInitiated,
    this.dateSubmitted,
    this.dateApproved,
    this.requestedById,
    this.approvedById,
    this.clearApprovedBy = false,
    this.customerPo,
    this.notes,
  });

  final String number;
  final String title;
  final int projectId;
  final ChangeOrderStatus? status;
  final String? pricingMethod;
  final String? reason;
  final String? description;
  final num? costImpact;
  final num? scheduleImpactDays;
  final String? dateInitiated;
  final String? dateSubmitted;
  final String? dateApproved;
  final int? requestedById;
  final int? approvedById;
  final bool clearApprovedBy;
  final String? customerPo;
  final String? notes;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Number': number,
      'Title': title,
      'Project': [projectId],
      if (status != null) 'Status': changeOrderStatusLabel(status!),
      if (pricingMethod != null) 'Pricing Method': pricingMethod,
      if (reason != null) 'Reason': reason,
      if (description != null) 'Description': description,
      if (costImpact != null) 'Cost Impact': costImpact,
      if (scheduleImpactDays != null)
        'Schedule Impact Days': scheduleImpactDays,
      if (dateInitiated != null) 'Date Initiated': dateInitiated,
      if (dateSubmitted != null) 'Date Submitted': dateSubmitted,
      if (dateApproved != null) 'Date Approved': dateApproved,
      if (requestedById != null) 'Requested By': [requestedById],
      if (clearApprovedBy)
        'Approved By': <int>[]
      else if (approvedById != null)
        'Approved By': [approvedById],
      if (customerPo != null) 'Customer PO #': customerPo,
      if (notes != null) 'Notes': notes,
    };
  }
}

class ChangeOrdersRepository {
  ChangeOrdersRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.changeOrdersTableId);

  Future<List<ChangeOrder>> fetchAll() async {
    final rows = await _getRowsTolerant(
      orderedQuery: {'order_by': '-Created On'},
      fallbackQuery: const {},
    );
    return rows.map(ChangeOrder.fromJson).toList();
  }

  Future<List<ChangeOrder>> fetchByProject(int projectId) async {
    final filter = {'filter__Project__link_row_has': '$projectId'};
    final rows = await _getRowsTolerant(
      orderedQuery: {...filter, 'order_by': 'Number'},
      fallbackQuery: filter,
    );
    return rows.map(ChangeOrder.fromJson).toList();
  }

  /// Runs [orderedQuery]; if Baserow rejects it with 400 (e.g. an `order_by`
  /// field that hasn't been created yet), retries with [fallbackQuery] so a
  /// schema mismatch degrades gracefully instead of breaking the whole list.
  Future<List<Map<String, dynamic>>> _getRowsTolerant({
    required Map<String, dynamic> orderedQuery,
    required Map<String, dynamic> fallbackQuery,
  }) async {
    try {
      return await _client.getRows(_endpoint, query: orderedQuery);
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) {
        return _client.getRows(_endpoint, query: fallbackQuery);
      }
      rethrow;
    }
  }

  Future<ChangeOrder> create(ChangeOrderInput input) async {
    final created = await _client.createRow(_endpoint, input.toBaserowBody());
    return ChangeOrder.fromJson(created);
  }

  Future<ChangeOrder> update(int rowId, Map<String, dynamic> body) async {
    final updated = await _client.updateRow(_endpoint, rowId, body);
    return ChangeOrder.fromJson(updated);
  }

  Future<void> delete(int rowId) => _client.deleteRow(_endpoint, rowId);

  /// Next per-project change-order number, e.g. `CO-003`. Derives the next
  /// sequence from the highest trailing integer already used on the project so
  /// gaps from deletions don't cause collisions.
  Future<String> nextNumberForProject(int projectId) async {
    final existing = await fetchByProject(projectId);
    return nextChangeOrderNumber(existing.map((c) => c.number));
  }
}

/// Pure helper (also unit-tested): next `CO-###` after the highest existing seq.
String nextChangeOrderNumber(Iterable<String> existingNumbers) {
  var maxSeq = 0;
  final re = RegExp(r'(\d+)\s*$');
  for (final n in existingNumbers) {
    final m = re.firstMatch(n.trim());
    if (m == null) continue;
    final seq = int.tryParse(m.group(1)!) ?? 0;
    if (seq > maxSeq) maxSeq = seq;
  }
  final next = maxSeq + 1;
  return 'CO-${next.toString().padLeft(3, '0')}';
}
