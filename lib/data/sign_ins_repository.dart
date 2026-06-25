import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/field_sign_in.dart';
import 'baserow_client.dart';

final signInsRepositoryProvider = Provider<SignInsRepository>(
  (ref) => SignInsRepository(ref.watch(baserowClientProvider)),
);

class SignInsRepository {
  SignInsRepository(this._client);
  final BaserowClient _client;

  String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.fieldSignInsTableId);

  String get _workDateField => AppConstants.field788SwappedEmployeeAndDate
      ? 'Employee'
      : 'Date';

  /// Baserow rejects `date_equals`; valid operator is `date_equal`. Values vary
  /// by field config (date-only vs include_time), so try yyyy-mm-dd first.
  Iterable<Map<String, dynamic>> _workDateEqualFilterQueries(String yyyyMmDd) {
    final field = _workDateField;
    final iso = baserow788WorkDateCell(yyyyMmDd);
    final isoNoMs = iso.replaceFirst(RegExp(r'\.\d{3}'), '');
    return [
      {'filter__${field}__date_equal': yyyyMmDd},
      if (isoNoMs != iso) {'filter__${field}__date_equal': isoNoMs},
      {'filter__${field}__date_equal': iso},
    ];
  }

  Future<List<FieldSignIn>> _clientFilterForWorkDate(String yyyyMmDd) async {
    final all = await fetchRecent();
    return all.where((e) => e.date == yyyyMmDd).toList()
      ..sort((a, b) => a.signedInAt.compareTo(b.signedInAt));
  }

  Future<List<FieldSignIn>?> _serverFilterForWorkDate(String yyyyMmDd) async {
    for (final query in _workDateEqualFilterQueries(yyyyMmDd)) {
      try {
        final rows = await _client.getRows(
          _endpoint,
          query: {...query, 'size': 200},
        );
        return rows.map(FieldSignIn.fromJson).toList()
          ..sort((a, b) => a.signedInAt.compareTo(b.signedInAt));
      } on DioException catch (e) {
        if (e.response?.statusCode == 400) continue;
        rethrow;
      }
    }
    return null;
  }

  Future<List<FieldSignIn>> fetchRecent({int limit = 400}) async {
    final rows = await _client.getRowsUpTo(_endpoint, limit: limit);
    final list = rows.map(FieldSignIn.fromJson).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  /// Rows for one calendar day (work date) — server filter with client fallback.
  Future<List<FieldSignIn>> fetchForWorkDate(String yyyyMmDd) async {
    final server = await _serverFilterForWorkDate(yyyyMmDd);
    if (server != null) return server;
    return _clientFilterForWorkDate(yyyyMmDd);
  }

  /// Rows whose work date falls in [start]..[end] inclusive (yyyy-mm-dd).
  Future<List<FieldSignIn>> fetchBetween(String start, String end) async {
    final field = _workDateField;
    final rangeAttempts = [
      {
        'filter__${field}__date_after_or_equal': start,
        'filter__${field}__date_before_or_equal': end,
      },
      {
        'filter__${field}__date_after_or_equal': baserow788WorkDateCell(start),
        'filter__${field}__date_before_or_equal': baserow788WorkDateCell(end),
      },
    ];
    for (final query in rangeAttempts) {
      try {
        final rows = await _client.getRowsUpTo(
          _endpoint,
          query: query,
          limit: 800,
        );
        return rows.map(FieldSignIn.fromJson).toList();
      } on DioException catch (e) {
        if (e.response?.statusCode == 400) continue;
        rethrow;
      }
    }
    final all = await fetchRecent(limit: 800);
    return all
        .where((e) =>
            e.date.compareTo(start) >= 0 && e.date.compareTo(end) <= 0)
        .toList();
  }

  Future<bool> hasSignInForDay({
    required int employeeId,
    required String date,
  }) async {
    final rows = await fetchForWorkDate(date);
    return rows.any((e) => e.employeeId == employeeId);
  }

  Future<FieldSignIn> create(
    FieldSignInInput input, {
    bool includeSignInTime = true,
  }) async {
    final row = await _client.createRow(
      _endpoint,
      input.toBaserowBody(includeSignInTime: includeSignInTime),
    );
    return FieldSignIn.fromJson(row);
  }

  Future<FieldSignIn> updateSignOut({
    required int rowId,
    required String signedOutAtIso,
    String? signOutSignatureBase64,
    String signOutAttestationsJson = '',
    int? recordedById,
    SignInSource? source,
  }) async {
    final body = <String, dynamic>{
      AppConstants.field788SignedOut: signedOutAtIso,
    };
    final sig = signOutSignatureBase64?.trim();
    if (AppConstants.field788SendSignature && sig != null && sig.isNotEmpty) {
      body[AppConstants.field788SignOutSignature] = sig;
      // Also store in the original `Signature` field, which is guaranteed to
      // exist (it backed the old sign-in signatures). This keeps the signature
      // visible even if the dedicated `Sign out Signature` column was never
      // added to table 788. Reading prefers signOut, then falls back here.
      body[AppConstants.field788Signature] = sig;
    }
    if (signOutAttestationsJson.trim().isNotEmpty) {
      body[AppConstants.field788SignOutAttestations] =
          signOutAttestationsJson.trim();
    }
    if (recordedById != null && recordedById > 0) {
      body[AppConstants.field788RecordedBy] = [recordedById];
    }
    if (source != null) {
      body[AppConstants.field788Source] = signInSourceLabel(source);
    }
    final row = await _client.updateRow(_endpoint, rowId, body);
    return FieldSignIn.fromJson(row);
  }

  Future<FieldSignIn> correctSignIn({
    required int rowId,
    required FieldSignInInput input,
  }) async {
    final row = await _client.updateRow(
      _endpoint,
      rowId,
      input.toBaserowBody(includeSignInTime: true),
    );
    return FieldSignIn.fromJson(row);
  }

  Future<FieldSignIn> updatePartial({
    required int rowId,
    required Map<String, dynamic> body,
  }) async {
    final row = await _client.updateRow(_endpoint, rowId, body);
    return FieldSignIn.fromJson(row);
  }

  Future<void> deleteRow(int rowId) async {
    if (rowId <= 0) return;
    await _client.deleteRow(_endpoint, rowId);
  }

  /// Updates long_text notes on table 788 (empty string clears display in Baserow).
  Future<FieldSignIn> updateNotes({
    required int rowId,
    required String notes,
  }) async {
    final row = await _client.updateRow(
      _endpoint,
      rowId,
      {AppConstants.field788Notes: notes},
    );
    return FieldSignIn.fromJson(row);
  }
}
