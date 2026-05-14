import 'package:hive/hive.dart';

import '../core/baserow_env.dart';

/// Hive keys for persisted auth.
abstract final class AuthHiveKeys {
  static const jwtAccess = 'jwt_access';
  static const jwtRefresh = 'jwt_refresh';
  /// Set to `'1'` when the user signed in via **748 — Auth Users** + database token.
  static const authViaAuthUsers748 = 'auth_via_auth_users_748';
  static const username = 'auth_username';
  static const email = 'auth_email';
  static const employeeId = 'auth_employee_id';
  static const employeeName = 'auth_employee_name';
  static const employeeRole = 'auth_employee_role';
}

enum AuthKind {
  anonymous,
  /// Baserow workspace JWT (`/api/user/token-auth/`).
  jwt,
  /// Table **748 — Auth Users** + `Authorization: Token …` from build.
  authUsersTable,
  testBypass,
}

/// Session + `Authorization` derivation for Baserow REST and same-host media.
class AuthState {
  const AuthState({
    required this.kind,
    this.jwtAccess = '',
    this.jwtRefresh = '',
    this.username = '',
    this.email = '',
    this.employeeId,
    this.employeeName = '',
    this.employeeRole = '',
  });

  factory AuthState.fromHive(Box<String> box) {
    final access = box.get(AuthHiveKeys.jwtAccess)?.trim() ?? '';
    final refresh = box.get(AuthHiveKeys.jwtRefresh)?.trim() ?? '';
    if (access.isNotEmpty) {
      final idRaw = box.get(AuthHiveKeys.employeeId)?.trim();
      return AuthState(
        kind: AuthKind.jwt,
        jwtAccess: access,
        jwtRefresh: refresh,
        username: box.get(AuthHiveKeys.username)?.trim() ?? '',
        email: box.get(AuthHiveKeys.email)?.trim() ?? '',
        employeeId: int.tryParse(idRaw ?? ''),
        employeeName: box.get(AuthHiveKeys.employeeName)?.trim() ?? '',
        employeeRole: box.get(AuthHiveKeys.employeeRole)?.trim() ?? '',
      );
    }

    final via748 =
        box.get(AuthHiveKeys.authViaAuthUsers748)?.trim() == '1';
    final token = BaserowEnv.databaseToken.trim();
    if (via748 && token.isNotEmpty) {
      final idRaw = box.get(AuthHiveKeys.employeeId)?.trim();
      return AuthState(
        kind: AuthKind.authUsersTable,
        username: box.get(AuthHiveKeys.username)?.trim() ?? '',
        email: box.get(AuthHiveKeys.email)?.trim() ?? '',
        employeeId: int.tryParse(idRaw ?? ''),
        employeeName: box.get(AuthHiveKeys.employeeName)?.trim() ?? '',
        employeeRole: box.get(AuthHiveKeys.employeeRole)?.trim() ?? '',
      );
    }

    return const AuthState(kind: AuthKind.anonymous);
  }

  const AuthState.testBypass({
    this.employeeRole = 'Office Admin',
    this.employeeName = 'Test user',
    this.email = 'test@example.com',
    this.username = 'test',
  })  : kind = AuthKind.testBypass,
        jwtAccess = '',
        jwtRefresh = '',
        employeeId = null;

  final AuthKind kind;
  final String jwtAccess;
  final String jwtRefresh;
  final String username;
  final String email;
  final int? employeeId;
  final String employeeName;
  final String employeeRole;

  static const String kTestJwtPlaceholder = '__test_jwt__';

  String? get authorizationHeader {
    switch (kind) {
      case AuthKind.testBypass:
        return 'JWT $kTestJwtPlaceholder';
      case AuthKind.jwt:
        if (jwtAccess.isEmpty) return null;
        return 'JWT $jwtAccess';
      case AuthKind.authUsersTable:
      case AuthKind.anonymous:
        final t = BaserowEnv.databaseToken.trim();
        return t.isEmpty ? null : 'Token $t';
    }
  }

  bool get canUseApp =>
      kind == AuthKind.jwt ||
      kind == AuthKind.authUsersTable ||
      kind == AuthKind.testBypass;

  String get shellDisplayName {
    if (employeeName.trim().isNotEmpty) return employeeName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    if (email.trim().isNotEmpty) return email.trim();
    if (kind == AuthKind.testBypass) return employeeName;
    return 'User';
  }

  String get shellRoleSubtitle {
    if (employeeRole.trim().isNotEmpty) return employeeRole.trim();
    return '';
  }

  AuthState clearedOfUserProfile() => AuthState(
        kind: kind,
        jwtAccess: jwtAccess,
        jwtRefresh: jwtRefresh,
        username: '',
        email: '',
        employeeId: null,
        employeeName: '',
        employeeRole: '',
      );
}
