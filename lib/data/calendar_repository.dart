import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/calendar_event.dart';
import 'baserow_client.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => CalendarRepository(ref.watch(baserowClientProvider)),
);

class CalendarEventInput {
  const CalendarEventInput({
    required this.title,
    required this.date,
    required this.projectId,
    this.endDate = '',
    this.time = '',
    this.eventType = '',
    this.description = '',
    this.createdById,
  });

  final String title;
  final String date;
  final int projectId;
  final String endDate;
  final String time;
  final String eventType;
  final String description;
  final int? createdById;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Title': title,
      'Date': date,
      'Project': [projectId],
      if (endDate.isNotEmpty) 'End Date': endDate,
      if (time.isNotEmpty) 'Time': time,
      if (eventType.isNotEmpty) 'Event Type': eventType,
      if (description.isNotEmpty) 'Description': description,
      if (createdById != null) 'Created By': [createdById],
    };
  }
}

class CalendarRepository {
  CalendarRepository(this._client);
  final BaserowClient _client;

  Future<List<CalendarEvent>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.calendarEventsTableId),
      query: {
        'filter__Project__link_row_has': '$projectId',
        'order_by': 'Date',
      },
    );
    return rows.map(CalendarEvent.fromJson).toList();
  }

  Future<List<CalendarEvent>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.calendarEventsTableId),
      query: {'order_by': 'Date'},
    );
    return rows.map(CalendarEvent.fromJson).toList();
  }

  Future<CalendarEvent> create(CalendarEventInput input) async {
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.calendarEventsTableId),
      input.toBaserowBody(),
    );
    return CalendarEvent.fromJson(created);
  }

  Future<CalendarEvent> update(int rowId, CalendarEventInput input) async {
    final updated = await _client.updateRow(
      AppConstants.tableRowsEndpoint(AppConstants.calendarEventsTableId),
      rowId,
      input.toBaserowBody(),
    );
    return CalendarEvent.fromJson(updated);
  }

  Future<void> delete(int rowId) {
    return _client.deleteRow(
      AppConstants.tableRowsEndpoint(AppConstants.calendarEventsTableId),
      rowId,
    );
  }
}
