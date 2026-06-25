import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/change_order_line_item.dart';
import 'baserow_client.dart';

final changeOrderLineItemsRepositoryProvider =
    Provider<ChangeOrderLineItemsRepository>(
  (ref) => ChangeOrderLineItemsRepository(ref.watch(baserowClientProvider)),
);

/// One desired line-item state. [id] is null for a new (unsaved) line.
class ChangeOrderLineInput {
  const ChangeOrderLineInput({
    this.id,
    required this.type,
    required this.description,
    required this.quantity,
    required this.unit,
    required this.unitCost,
    required this.markupPercent,
  });

  final int? id;
  final ChangeOrderLineType type;
  final String description;
  final num quantity;
  final String unit;
  final num unitCost;
  final num markupPercent;

  num get lineTotal => quantity * unitCost * (1 + markupPercent / 100);

  Map<String, dynamic> toBaserowBody(int changeOrderId) {
    final name = description.trim().isEmpty
        ? changeOrderLineTypeLabel(type)
        : description.trim();
    return {
      'Name': name,
      'Change Order': [changeOrderId],
      'Type': changeOrderLineTypeLabel(type),
      'Description': description,
      'Quantity': quantity,
      'Unit': unit,
      'Unit Cost': unitCost,
      'Markup %': markupPercent,
    };
  }
}

class ChangeOrderLineItemsRepository {
  ChangeOrderLineItemsRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.changeOrderLineItemsTableId);

  Future<List<ChangeOrderLineItem>> fetchByChangeOrder(int changeOrderId) async {
    final rows = await _client.getRows(
      _endpoint,
      query: {'filter__Change Order__link_row_has': '$changeOrderId'},
    );
    return rows.map(ChangeOrderLineItem.fromJson).toList();
  }

  Future<ChangeOrderLineItem> create(
    int changeOrderId,
    ChangeOrderLineInput input,
  ) async {
    final created = await _client.createRow(
      _endpoint,
      input.toBaserowBody(changeOrderId),
    );
    return ChangeOrderLineItem.fromJson(created);
  }

  Future<void> delete(int rowId) => _client.deleteRow(_endpoint, rowId);

  /// Reconcile the saved line items for a change order against [desired]:
  /// create rows without an id, patch rows that still exist, and delete rows
  /// that were removed from the editor. Returns the resulting line items.
  Future<List<ChangeOrderLineItem>> replaceForChangeOrder({
    required int changeOrderId,
    required List<ChangeOrderLineInput> desired,
  }) async {
    final existing = await fetchByChangeOrder(changeOrderId);
    final keptIds = desired
        .where((d) => d.id != null)
        .map((d) => d.id!)
        .toSet();

    for (final row in existing) {
      if (!keptIds.contains(row.id)) {
        await _client.deleteRow(_endpoint, row.id);
      }
    }

    for (final line in desired) {
      final body = line.toBaserowBody(changeOrderId);
      if (line.id == null) {
        await _client.createRow(_endpoint, body);
      } else {
        await _client.updateRow(_endpoint, line.id!, body);
      }
    }

    return fetchByChangeOrder(changeOrderId);
  }
}
