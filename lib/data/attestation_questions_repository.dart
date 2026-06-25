import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/time_attestation_question.dart';
import 'baserow_client.dart';

final attestationQuestionsRepositoryProvider =
    Provider<AttestationQuestionsRepository>(
  (ref) => AttestationQuestionsRepository(ref.watch(baserowClientProvider)),
);

class AttestationQuestionsRepository {
  AttestationQuestionsRepository(this._client);
  final BaserowClient _client;

  String get _endpoint => AppConstants.tableRowsEndpoint(
        AppConstants.timeAttestationQuestionsTableId,
      );

  Future<List<TimeAttestationQuestion>> fetchActive() async {
    try {
      final rows = await _client.getRows(
        _endpoint,
        query: {
          'filter__Active__boolean': 'true',
          'order_by': 'Sort Order',
        },
      );
      return _sort(rows.map(TimeAttestationQuestion.fromJson).toList());
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 || e.response?.statusCode == 400) {
        return const [];
      }
      rethrow;
    }
  }

  Future<List<TimeAttestationQuestion>> fetchForSignIn() async {
    final all = await fetchActive();
    return all.where((q) => q.appliesForSignIn()).toList();
  }

  Future<List<TimeAttestationQuestion>> fetchForSignOut() async {
    final all = await fetchActive();
    return all.where((q) => q.appliesForSignOut()).toList();
  }

  List<TimeAttestationQuestion> _sort(List<TimeAttestationQuestion> list) {
    list.sort((a, b) {
      final c = a.sortOrder.compareTo(b.sortOrder);
      if (c != 0) return c;
      return a.question.toLowerCase().compareTo(b.question.toLowerCase());
    });
    return list;
  }
}
