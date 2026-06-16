import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/toolbox_talk_topic.dart';
import 'baserow_client.dart';

final toolboxTalkTopicsRepositoryProvider =
    Provider<ToolboxTalkTopicsRepository>(
  (ref) => ToolboxTalkTopicsRepository(ref.watch(baserowClientProvider)),
);

class ToolboxTalkTopicsRepository {
  ToolboxTalkTopicsRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.toolboxTalkTopicsTableId);

  Future<List<ToolboxTalkTopic>> fetchActive() async {
    try {
      final rows = await _client.getRows(
        _endpoint,
        query: {
          'filter__Active__boolean': 'true',
          'order_by': 'Topic',
        },
      );
      return rows.map(ToolboxTalkTopic.fromJson).toList();
    } on DioException catch (e) {
      if (e.response?.statusCode != 400) rethrow;
    }
    final all = await fetchAll();
    return all.where((t) => t.active).toList();
  }

  Future<List<ToolboxTalkTopic>> fetchAll() async {
    List<Map<String, dynamic>> rows;
    try {
      rows = await _client.getRows(_endpoint, query: {'order_by': 'Topic'});
    } on DioException catch (e) {
      if (e.response?.statusCode != 400) rethrow;
      rows = await _client.getRows(_endpoint);
    }
    final topics = rows.map(ToolboxTalkTopic.fromJson).toList()
      ..sort((a, b) => a.title.compareTo(b.title));
    return topics;
  }
}
