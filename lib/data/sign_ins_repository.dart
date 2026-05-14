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

  Future<List<FieldSignIn>> fetchRecent({int limit = 400}) async {
    // Avoid server `order_by` on 788: `-Date` can 400 if types are swapped; some
    // Baserow builds reject `order_by=id` when using user_field_names. Sort
    // client-side by row id instead.
    final rows = await _client.getRowsUpTo(_endpoint, limit: limit);
    final list = rows.map(FieldSignIn.fromJson).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  /// Rows for one calendar day (work date).
  Future<List<FieldSignIn>> fetchForWorkDate(String yyyyMmDd) async {
    final all = await fetchRecent();
    return all.where((e) => e.date == yyyyMmDd).toList()
      ..sort((a, b) => a.signedInAt.compareTo(b.signedInAt));
  }

  /// Rows whose work date falls in [start]..[end] inclusive (yyyy-mm-dd).
  Future<List<FieldSignIn>> fetchBetween(String start, String end) async {
    final all = await fetchRecent(limit: 800);
    return all
        .where((e) => e.date.compareTo(start) >= 0 && e.date.compareTo(end) <= 0)
        .toList();
  }

  /// Whether this employee already has a sign-in for the work date.
  Future<bool> hasSignInForDay({
    required int employeeId,
    required String date,
  }) async {
    final rows = await fetchForWorkDate(date);
    return rows.any((e) => e.employeeId == employeeId);
  }

  Future<FieldSignIn> create(FieldSignInInput input) async {
    final row = await _client.createRow(_endpoint, input.toBaserowBody());
    return FieldSignIn.fromJson(row);
  }

  /// Sets clock-out time on an existing sign-in row (table 788).
  Future<FieldSignIn> updateSignOut({
    required int rowId,
    required String signedOutAtIso,
  }) async {
    final row = await _client.updateRow(
      _endpoint,
      rowId,
      {AppConstants.field788SignedOut: signedOutAtIso},
    );
    return FieldSignIn.fromJson(row);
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
