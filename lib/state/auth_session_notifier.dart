import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../core/baserow_env.dart';
import '../core/constants.dart';
import '../data/auth_users_table_login.dart';
import '../models/employee.dart';
import 'auth_state.dart';

final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// Test-only session (widget tests avoid network + LoginPage gate).
final kAuthBypassState =
    AuthState.testBypass(employeeRole: 'Office Admin');

class AuthNotifier extends Notifier<AuthState> {
  Box<String> get _box => Hive.box<String>('settings');

  @override
  AuthState build() => AuthState.fromHive(_box);

  Future<(String?, String)> login({
    required String username,
    required String password,
  }) async {
    final trimmedUser = username.trim();
    final dbToken = BaserowEnv.databaseToken.trim();
    if (dbToken.isNotEmpty) {
      return _loginWithAuthUsersTable(trimmedUser, password, dbToken);
    }
    return _loginWithJwt(trimmedUser, password);
  }

  Future<(String?, String)> _loginWithAuthUsersTable(
    String emailHint,
    String password,
    String databaseToken,
  ) async {
    final dio = AuthUsersTableLogin.databaseTokenDio(databaseToken);
    final fieldId = await AuthUsersTableLogin.passwordFieldId(
      dio,
      AppConstants.authUsersTableId,
    );
    if (fieldId == null) {
      return (
        'Auth Users (748): no Password field, or name does not match '
        '"${AppConstants.authUsersPasswordFieldName}".',
        '',
      );
    }
    final row = await AuthUsersTableLogin.findActiveRow(
      dio,
      AppConstants.authUsersTableId,
      emailHint,
    );
    if (row == null) {
      return ('No active account found for this email.', '');
    }
    try {
      await AuthUsersTableLogin.verifyPassword(
        dio: dio,
        fieldId: fieldId,
        rowId: row.id,
        password: password,
      );
    } on DioException catch (e) {
      return (_messageFromDio(e), '');
    } catch (e) {
      return ('$e', '');
    }

    await _box.delete(AuthHiveKeys.jwtAccess);
    await _box.delete(AuthHiveKeys.jwtRefresh);
    await _box.put(AuthHiveKeys.authViaAuthUsers748, '1');
    await _clearProfileCache();

    await _box.put(AuthHiveKeys.username, row.name.isNotEmpty ? row.name : row.email);
    await _box.put(AuthHiveKeys.email, row.email);
    state = AuthState.fromHive(_box);

    final matched = await _fetchEmployeeMatch(dio, row.email);
    if (matched != null) {
      await _box.put(AuthHiveKeys.employeeId, '${matched.id}');
      await _box.put(AuthHiveKeys.employeeName, matched.name);
      await _box.put(AuthHiveKeys.employeeRole, matched.role);
    } else {
      await _box.delete(AuthHiveKeys.employeeId);
      await _box.put(AuthHiveKeys.employeeName, state.shellDisplayName);
      await _box.put(
        AuthHiveKeys.employeeRole,
        'Linked user — add Email on Employees (745)',
      );
    }
    state = AuthState.fromHive(_box);
    return (null, state.email);
  }

  Future<(String?, String)> _loginWithJwt(
    String trimmedUser,
    String password,
  ) async {
    final anon = Dio(
      BaseOptions(
        baseUrl: BaserowEnv.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        validateStatus: (s) => s != null && s < 600,
        headers: {
          Headers.contentTypeHeader: Headers.jsonContentType,
          Headers.acceptHeader: Headers.jsonContentType,
        },
        responseType: ResponseType.json,
      ),
    );
    Response<dynamic> res;
    try {
      res = await anon.post<dynamic>(
        'user/token-auth/',
        data: {'username': trimmedUser, 'password': password},
      );
    } on DioException catch (e) {
      return (_messageFromDio(e), '');
    }

    final data = _coerceResponseBody(res.data);
    final code = res.statusCode ?? 0;
    if (code < 200 || code >= 300) {
      var msg = _apiErrorMessage(data, code);
      if (code == 401 && BaserowEnv.databaseToken.trim().isEmpty) {
        msg =
            '$msg\n\n'
            'To sign in with Auth Users (Baserow table 748), this app must be built '
            'with BASEROW_DATABASE_TOKEN. For web, pass '
            '--dart-define=BASEROW_DATABASE_TOKEN=… '
            '(and restart the dev server / rebuild), then use your 748 email and password.';
      }
      return (msg, '');
    }

    final access = _pickAccessToken(data);
    var refresh = _pickRefreshToken(data);
    if (access == null || access.isEmpty) {
      final keys = data.keys.map((k) => k.toString()).join(', ');
      return (
        keys.isEmpty
            ? 'Login succeeded (HTTP $code) but the body was empty — check BASEROW_BASE_URL and network/proxy.'
            : 'Login response had no JWT field (access/token). Keys: $keys',
        '',
      );
    }
    if (refresh == null || refresh.isEmpty) refresh = access;

    await _box.delete(AuthHiveKeys.authViaAuthUsers748);
    await _box.put(AuthHiveKeys.jwtAccess, access);
    await _box.put(AuthHiveKeys.jwtRefresh, refresh);
    await _clearProfileCache();

    state = AuthState.fromHive(_box);

    final accountDio = Dio(
      BaseOptions(
        baseUrl: BaserowEnv.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        validateStatus: (s) => s != null && s < 600,
        headers: {'Authorization': 'JWT $access'},
      ),
    );

    try {
      final accRes = await accountDio.get<Map<String, dynamic>>('user/account/');
      final acc = accRes.data ?? {};
      final emailAcc =
          _firstString(acc, ['email', 'username', 'Email']) ?? trimmedUser;
      final nameAcc =
          _firstString(acc, ['username', 'name']) ?? trimmedUser;

      await _box.put(AuthHiveKeys.username, nameAcc);
      await _box.put(AuthHiveKeys.email, emailAcc);
      state = AuthState.fromHive(_box);

      final matched = await _fetchEmployeeMatch(accountDio, emailAcc);
      if (matched != null) {
        await _box.put(AuthHiveKeys.employeeId, '${matched.id}');
        await _box.put(AuthHiveKeys.employeeName, matched.name);
        await _box.put(AuthHiveKeys.employeeRole, matched.role);
      } else {
        await _box.delete(AuthHiveKeys.employeeId);
        await _box.put(AuthHiveKeys.employeeName, state.shellDisplayName);
        await _box.put(
          AuthHiveKeys.employeeRole,
          'Linked user — add Email on Employees (745)',
        );
      }
      state = AuthState.fromHive(_box);
    } catch (_) {
      await _box.put(AuthHiveKeys.username, trimmedUser);
      await _box.put(AuthHiveKeys.email, trimmedUser);
      state = AuthState.fromHive(_box);
    }

    return (null, state.email);
  }

  Future<void> logout() async {
    for (final k in [
      AuthHiveKeys.jwtAccess,
      AuthHiveKeys.jwtRefresh,
      AuthHiveKeys.authViaAuthUsers748,
      AuthHiveKeys.username,
      AuthHiveKeys.email,
      AuthHiveKeys.employeeId,
      AuthHiveKeys.employeeName,
      AuthHiveKeys.employeeRole,
    ]) {
      await _box.delete(k);
    }
    state = AuthState.fromHive(_box);
  }

  Future<void> _clearProfileCache() async {
    for (final k in [
      AuthHiveKeys.username,
      AuthHiveKeys.email,
      AuthHiveKeys.employeeId,
      AuthHiveKeys.employeeName,
      AuthHiveKeys.employeeRole,
    ]) {
      await _box.delete(k);
    }
  }

  static String _trim(Object? o) => (o ?? '').toString().trim();

  static String? _firstString(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  Future<Employee?> _fetchEmployeeMatch(Dio dio, String emailHint) async {
    final hint = emailHint.trim().toLowerCase();
    if (hint.isEmpty) return null;
    try {
      final res = await dio.get<Map<String, dynamic>>(
        AppConstants.tableRowsEndpoint(AppConstants.employeesTableId),
        queryParameters: {
          'user_field_names': 'true',
          'size': 200,
          'filter__Active__boolean': 'true',
          'order_by': 'First Name',
        },
      );
      final results = (res.data?['results'] as List?) ?? const [];
      Employee? fuzzy;
      for (final item in results) {
        if (item is! Map) continue;
        try {
          final e = Employee.fromJson(item.cast<String, dynamic>());
          final em = e.email.trim().toLowerCase();
          if (em.isEmpty) continue;
          if (em == hint) return e;
          if (hint.contains('@') &&
              hint.split('@').first == em.split('@').first) {
            fuzzy ??= e;
          }
        } catch (_) {}
      }
      return fuzzy;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _coerceResponseBody(dynamic raw) {
    if (raw == null) return {};
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String) {
      final t = raw.trim();
      if (t.isEmpty) return {};
      try {
        final decoded = jsonDecode(t);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return {};
  }

  static String? _pickAccessToken(Map<String, dynamic> data) {
    for (final key in [
      'access',
      'token',
      'access_token',
      'auth_token',
      'jwt',
    ]) {
      final v = _trim(data[key]);
      if (v.isNotEmpty) return v;
    }
    final nested = data['data'];
    if (nested is Map) {
      final m = Map<String, dynamic>.from(nested);
      for (final key in ['access', 'token', 'access_token', 'auth_token']) {
        final v = _trim(m[key]);
        if (v.isNotEmpty) return v;
      }
    }
    return null;
  }

  static String? _pickRefreshToken(Map<String, dynamic> data) {
    for (final key in ['refresh', 'refresh_token']) {
      final v = _trim(data[key]);
      if (v.isNotEmpty) return v;
    }
    final nested = data['data'];
    if (nested is Map) {
      final m = Map<String, dynamic>.from(nested);
      for (final key in ['refresh', 'refresh_token']) {
        final v = _trim(m[key]);
        if (v.isNotEmpty) return v;
      }
    }
    return null;
  }

  static String _apiErrorMessage(Map<String, dynamic> data, int code) {
    final d = data['detail'];
    if (d is String && d.isNotEmpty) return d;
    if (d is List && d.isNotEmpty) {
      return d.map((e) => e.toString()).join(' ');
    }
    final err = data['error'];
    if (err is String && err.isNotEmpty) return err;
    if (err is Map) return err.toString();
    return 'Login failed (HTTP $code)';
  }

  static String _messageFromDio(DioException e) {
    final raw = e.response?.data;
    if (raw != null) {
      final m = _coerceResponseBody(raw);
      if (m.isNotEmpty) {
        return _apiErrorMessage(m, e.response?.statusCode ?? 0);
      }
    }
    return e.message ?? 'Login failed';
  }
}
