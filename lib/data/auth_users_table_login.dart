import 'package:dio/dio.dart';

import '../core/constants.dart';

/// Row from **748 — Auth Users** (see BASEROW_SCHEMA.md), without password data.
final class AuthUserRow748 {
  const AuthUserRow748({
    required this.id,
    required this.name,
    required this.email,
  });

  final int id;
  final String name;
  final String email;
}

/// Login helpers for table [AppConstants.authUsersTableId] using a
/// workspace **database token** and Baserow's Password-field authenticate API.
final class AuthUsersTableLogin {
  AuthUsersTableLogin._();

  /// Dio client for table REST with `Authorization: Token …`.
  static Dio databaseTokenDio(String databaseToken) => Dio(
        BaseOptions(
          baseUrl: AppConstants.baserowBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          validateStatus: (s) => s != null && s < 600,
          headers: {
            Headers.contentTypeHeader: Headers.jsonContentType,
            Headers.acceptHeader: Headers.jsonContentType,
            'Authorization': 'Token $databaseToken',
          },
          responseType: ResponseType.json,
        ),
      );

  /// Resolves the **Password** field id. The field must have
  /// **Allow API endpoint authentication** enabled in Baserow.
  static Future<int?> passwordFieldId(
    Dio dio,
    int tableId,
  ) async {
    final res = await dio.get<dynamic>('database/fields/table/$tableId/');
    final list = _normalizeListPayload(res.data);
    for (final raw in list) {
      final m = _asMap(raw);
      if (m.isEmpty) continue;
      final name = _trim(m['name']);
      final type = _trim(m['type']).toLowerCase();
      if (type != 'password') continue;
      if (name == AppConstants.authUsersPasswordFieldName) {
        final id = m['id'];
        if (id is int) return id;
        return int.tryParse(id?.toString() ?? '');
      }
    }
    for (final raw in list) {
      final m = _asMap(raw);
      if (m.isEmpty) continue;
      final type = _trim(m['type']).toLowerCase();
      if (type != 'password') continue;
      final id = m['id'];
      if (id is int) return id;
      final parsed = int.tryParse(id?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  /// Returns an active row whose email matches [emailHint] (trimmed, case-insensitive).
  static Future<AuthUserRow748?> findActiveRow(
    Dio dio,
    int tableId,
    String emailHint,
  ) async {
    final email = emailHint.trim();
    if (email.isEmpty) return null;
    final want = email.toLowerCase();
    final res = await dio.get<dynamic>(
      AppConstants.tableRowsEndpoint(tableId),
      queryParameters: {
        'user_field_names': 'true',
        'size': '50',
        'filter__${AppConstants.authUsersEmailFieldName}__equal': email,
        'filter__${AppConstants.authUsersActiveFieldName}__boolean': 'true',
      },
    );
    final data = _asMap(res.data);
    final results = (data['results'] as List?) ?? const [];
    AuthUserRow748? pick;
    for (final raw in results) {
      final m = _asMap(raw);
      if (m.isEmpty) continue;
      final rowEmail = _trim(m[AppConstants.authUsersEmailFieldName]).toLowerCase();
      if (rowEmail != want) continue;
      final id = m['id'];
      final rowId = id is int ? id : int.tryParse(id?.toString() ?? '');
      if (rowId == null) continue;
      pick = AuthUserRow748(
        id: rowId,
        name: _trim(m[AppConstants.authUsersNameFieldName]),
        email: _trim(m[AppConstants.authUsersEmailFieldName]),
      );
      break;
    }
    return pick;
  }

  /// Verifies password for [rowId] against the password [fieldId].
  ///
  /// Baserow 1.34+ uses `POST /api/database/fields/password-authentication/`
  /// with JSON `{ field_id, row_id, password }` and `{ "is_correct": true | false }`.
  static Future<void> verifyPassword({
    required Dio dio,
    required int fieldId,
    required int rowId,
    required String password,
  }) async {
    Future<void> tryOfficial() async {
      final res = await dio.post<dynamic>(
        'database/fields/password-authentication/',
        data: {
          'field_id': fieldId,
          'row_id': rowId,
          'password': password,
        },
      );
      final code = res.statusCode ?? 0;
      if (code < 200 || code >= 300) {
        final body = _asMap(res.data);
        throw Exception(
          body.isNotEmpty ? _detailFromMap(body) : 'Login failed (HTTP $code)',
        );
      }
      final body = _asMap(res.data);
      final ok = body['is_correct'];
      if (ok == false) {
        throw Exception('Invalid email or password');
      }
      if (ok == true) return;
      return;
    }

    try {
      await tryOfficial();
      return;
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
    }

    const legacyPaths = [
      'database/fields/{id}/authenticate-row/',
      'database/fields/{id}/authenticate_row/',
    ];
    DioException? lastDio;
    for (final pathTpl in legacyPaths) {
      final path = pathTpl.replaceAll('{id}', '$fieldId');
      try {
        final res = await dio.post<dynamic>(
          path,
          data: {'row_id': rowId, 'password': password},
        );
        final code = res.statusCode ?? 0;
        if (code == 404) continue;
        if (code >= 200 && code < 300) return;
        final body = _asMap(res.data);
        throw Exception(
          body.isNotEmpty ? _detailFromMap(body) : 'Login failed (HTTP $code)',
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          lastDio = e;
          continue;
        }
        rethrow;
      }
    }
    final msg = lastDio != null
        ? 'Password authentication API returned 404. On the Password field in table ${AppConstants.authUsersTableId}, enable Allow API endpoint authentication. If Baserow is older than 1.34, upgrade or check your database API docs.'
        : 'Password authentication failed.';
    throw StateError(msg);
  }

  static List<dynamic> _normalizeListPayload(dynamic raw) {
    if (raw is List) return raw;
    final m = _asMap(raw);
    final r = m['results'];
    if (r is List) return r;
    return const [];
  }

  static Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return {};
  }

  static String _trim(Object? o) => (o ?? '').toString().trim();

  static String _detailFromMap(Map<String, dynamic> data) {
    final d = data['detail'];
    if (d is String && d.isNotEmpty) return d;
    if (d is List && d.isNotEmpty) {
      return d.map((e) => e.toString()).join(' ');
    }
    final err = data['error'];
    if (err is String && err.isNotEmpty) return err;
    return 'Request failed';
  }
}
