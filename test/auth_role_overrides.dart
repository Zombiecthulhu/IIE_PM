import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:iie_pm/state/auth_session_notifier.dart';
import 'package:iie_pm/state/auth_state.dart';

/// Widget tests with a fixed employee role (no Hive / network).
class RoleAuthNotifier extends AuthNotifier {
  RoleAuthNotifier(this.role);

  final String role;

  @override
  AuthState build() => AuthState(
        kind: AuthKind.jwt,
        jwtAccess: 'widget-test-token',
        employeeRole: role,
      );

  @override
  Future<(String?, String)> login({
    required String username,
    required String password,
  }) async =>
      (null, 'test@example.com');

  @override
  Future<void> logout() async {}
}

List<Override> authOverridesForRole(String role) => [
      authNotifierProvider.overrideWith(() => RoleAuthNotifier(role)),
    ];
