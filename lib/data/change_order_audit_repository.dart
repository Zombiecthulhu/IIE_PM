import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/change_order_audit_log.dart';
import 'baserow_client.dart';

final changeOrderAuditRepositoryProvider =
    Provider<ChangeOrderAuditRepository>(
  (ref) => ChangeOrderAuditRepository(ref.watch(baserowClientProvider)),
);

class ChangeOrderAuditRepository {
  ChangeOrderAuditRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.changeOrderAuditLogTableId);

  /// Append an audit entry. Audit logging must never break the primary action,
  /// so a missing/misconfigured table (404/400) is swallowed.
  Future<void> append(ChangeOrderAuditInput input) async {
    try {
      await _client.createRow(_endpoint, input.toBaserowBody());
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404 || code == 400) return;
      rethrow;
    }
  }

  Future<List<ChangeOrderAuditEntry>> fetchForChangeOrder(
    int changeOrderId, {
    int limit = 30,
  }) async {
    try {
      final rows = await _client.getRowsUpTo(
        _endpoint,
        query: {
          'filter__Entity Row ID__equal': '$changeOrderId',
          'order_by': '-Timestamp',
        },
        limit: limit,
      );
      return rows.map(ChangeOrderAuditEntry.fromJson).toList();
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404 || code == 400) return const [];
      rethrow;
    }
  }
}
