import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/time_audit_log.dart';
import 'baserow_client.dart';

final timeAuditRepositoryProvider = Provider<TimeAuditRepository>(
  (ref) => TimeAuditRepository(ref.watch(baserowClientProvider)),
);

class TimeAuditRepository {
  TimeAuditRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.timeAuditLogTableId);

  Future<TimeAuditLogEntry> append(TimeAuditLogInput input) async {
    try {
      final row = await _client.createRow(_endpoint, input.toBaserowBody());
      return TimeAuditLogEntry.fromJson(row);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 || e.response?.statusCode == 400) {
        throw StateError(
          'Time Audit Log table (792) is not configured in Baserow yet.',
        );
      }
      rethrow;
    }
  }

  Future<List<TimeAuditLogEntry>> fetchForEntity({
    required TimeAuditEntity entity,
    required int entityRowId,
    int limit = 20,
  }) async {
    try {
      final rows = await _client.getRowsUpTo(
        _endpoint,
        query: {
          'filter__Entity__single_select_equal': timeAuditEntityLabel(entity),
          'filter__Entity Row ID__equal': '$entityRowId',
          'order_by': '-Timestamp',
        },
        limit: limit,
      );
      return rows.map(TimeAuditLogEntry.fromJson).toList();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 || e.response?.statusCode == 400) {
        return const [];
      }
      rethrow;
    }
  }

  Future<TimeAuditLogEntry?> latestForEntity({
    required TimeAuditEntity entity,
    required int entityRowId,
  }) async {
    final rows = await fetchForEntity(entity: entity, entityRowId: entityRowId);
    return rows.isEmpty ? null : rows.first;
  }
}
