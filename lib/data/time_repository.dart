import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/time_entry_line.dart';
import 'baserow_client.dart';

String _linesEndpoint() =>
    AppConstants.tableRowsEndpoint(AppConstants.timeEntryLinesTableId);

final timeRepositoryProvider = Provider<TimeRepository>(
  (ref) => TimeRepository(ref.watch(baserowClientProvider)),
);

class TimeRepository {
  TimeRepository(this._client);
  final BaserowClient _client;

  Future<List<TimeEntryLine>> fetchByDailyTimeSheet(int sheetId) async {
    if (sheetId <= 0) return const [];
    // Cannot use order_by=id with user_field_names=true — `id` is not a user field.
    final rows = await _client.getRows(
      _linesEndpoint(),
      query: {
        'filter__Daily Time Sheet__link_row_has': '$sheetId',
        'size': 200,
      },
    );
    final lines = rows.map(TimeEntryLine.fromJson).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return lines;
  }

  /// Lines whose sheet [date] lookup falls in \[start, end] (client-filtered).
  Future<List<TimeEntryLine>> fetchBetweenDates(String start, String end) async {
    final rows = await _client.getRowsUpTo(
      _linesEndpoint(),
      query: const {'order_by': '-Date'},
      limit: 500,
    );
    final lines = rows.map(TimeEntryLine.fromJson).toList();
    return lines
        .where((l) =>
            l.date.compareTo(start) >= 0 && l.date.compareTo(end) <= 0)
        .toList();
  }

  Future<List<TimeEntryLine>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      _linesEndpoint(),
      query: {
        'filter__Project__link_row_has': '$projectId',
        'order_by': '-Date',
        'size': 200,
      },
    );
    return rows.map(TimeEntryLine.fromJson).toList();
  }

  Future<List<TimeEntryLine>> fetchAll() async {
    final rows = await _client.getRows(
      _linesEndpoint(),
      query: {'order_by': '-Date', 'size': 200},
    );
    return rows.map(TimeEntryLine.fromJson).toList();
  }

  Future<TimeEntryLine> createLine(TimeEntryLineInput input) async {
    final row = await _client.createRow(_linesEndpoint(), input.toBaserowBody());
    return TimeEntryLine.fromJson(row);
  }

  Future<TimeEntryLine> updateLine(int lineId, TimeEntryLineInput input) async {
    final row = await _client.updateRow(
      _linesEndpoint(),
      lineId,
      input.toBaserowBody(),
    );
    return TimeEntryLine.fromJson(row);
  }

  Future<void> deleteLine(int lineId) async {
    if (lineId <= 0) return;
    await _client.deleteRow(_linesEndpoint(), lineId);
  }
}
