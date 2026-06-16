import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/toolbox_talk.dart';
import 'baserow_client.dart';

final toolboxTalksRepositoryProvider = Provider<ToolboxTalksRepository>(
  (ref) => ToolboxTalksRepository(ref.watch(baserowClientProvider)),
);

class ToolboxTalkInput {
  const ToolboxTalkInput({
    required this.projectId,
    required this.date,
    required this.topicId,
    this.attendeeIds = const [],
    this.presentedById,
    this.location = '',
    this.notes = '',
  });

  final int projectId;
  final String date;
  final int topicId;
  final List<int> attendeeIds;
  final int? presentedById;
  final String location;
  final String notes;

  Map<String, dynamic> toBaserowBody() {
    return {
      AppConstants.toolboxTalkDateFieldName: date,
      AppConstants.toolboxTalkProjectFieldName: [projectId],
      'Topic': [topicId],
      if (attendeeIds.isNotEmpty) 'Attendees': attendeeIds,
      if (presentedById != null) 'Presented By': [presentedById],
      if (location.isNotEmpty) 'Location': location,
      if (notes.isNotEmpty) 'Notes': notes,
    };
  }
}

class ToolboxTalksRepository {
  ToolboxTalksRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.toolboxTalksTableId);

  /// Keeps only talks for [projectId], newest date first.
  static List<ToolboxTalk> filterAndSortByProject(
    Iterable<ToolboxTalk> talks,
    int projectId,
  ) {
    final out = talks.where((t) => t.projectId == projectId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  Future<List<ToolboxTalk>> fetchByProject(int projectId) async {
    // Some Baserow builds 400 on `order_by=-Date` or project filters for new
    // tables — fetch without fragile server params, then filter client-side.
    final rows = await _fetchRowsTolerant(projectId);
    return filterAndSortByProject(rows.map(ToolboxTalk.fromJson), projectId);
  }

  Future<List<Map<String, dynamic>>> _fetchRowsTolerant(int projectId) async {
    try {
      return await _client.getRows(
        _endpoint,
        query: {
          'filter__${AppConstants.toolboxTalkProjectFieldName}__link_row_has':
              '$projectId',
        },
      );
    } on DioException catch (e) {
      if (e.response?.statusCode != 400) rethrow;
      return _client.getRows(_endpoint);
    }
  }

  Future<ToolboxTalk> create(ToolboxTalkInput input) async {
    final created = await _client.createRow(_endpoint, input.toBaserowBody());
    return ToolboxTalk.fromJson(created);
  }
}
