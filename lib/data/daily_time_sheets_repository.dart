import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/daily_time_sheet.dart';
import 'baserow_client.dart';

final dailyTimeSheetsRepositoryProvider = Provider<DailyTimeSheetsRepository>(
  (ref) => DailyTimeSheetsRepository(ref.watch(baserowClientProvider)),
);

class DailyTimeSheetsRepository {
  DailyTimeSheetsRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.dailyTimeSheetsTableId);

  Future<List<DailyTimeSheet>> fetchRecent({int limit = 200}) async {
    final rows = await _client.getRowsUpTo(
      _endpoint,
      query: const {'order_by': '-Date'},
      limit: limit,
    );
    return rows.map(DailyTimeSheet.fromJson).toList();
  }

  Future<List<DailyTimeSheet>> fetchBetween({
    required String start,
    required String end,
    int? foremanId,
  }) async {
    final all = await fetchRecent(limit: 400);
    return all
        .where((s) =>
            s.date.compareTo(start) >= 0 &&
            s.date.compareTo(end) <= 0 &&
            (foremanId == null || s.foremanId == foremanId))
        .toList();
  }

  Future<DailyTimeSheet?> findSheet({
    required String date,
    required int foremanId,
  }) async {
    final all = await fetchRecent(limit: 400);
    try {
      return all.firstWhere(
        (s) => s.date == date && s.foremanId == foremanId,
      );
    } catch (_) {
      return null;
    }
  }

  Future<DailyTimeSheet> create(DailyTimeSheetInput input) async {
    final row = await _client.createRow(_endpoint, input.toBaserowBody());
    return DailyTimeSheet.fromJson(row);
  }

  /// Deletes the sheet row (765). Cascade the 766 lines first via TimeRepository.
  Future<void> deleteSheet(int sheetId) async {
    if (sheetId <= 0) return;
    await _client.deleteRow(_endpoint, sheetId);
  }

  Future<DailyTimeSheet> update({
    required int sheetId,
    String? status,
    String? notes,
    String? date,
    int? foremanId,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['Status'] = status;
    if (notes != null) body['Notes'] = notes;
    if (date != null) body['Date'] = date;
    if (foremanId != null && foremanId > 0) body['Foreman'] = [foremanId];
    final row = await _client.updateRow(_endpoint, sheetId, body);
    return DailyTimeSheet.fromJson(row);
  }
}
