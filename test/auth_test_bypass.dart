import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:iie_pm/state/auth_session_notifier.dart';
import 'package:iie_pm/state/auth_state.dart';

/// Widget / integration tests: skip LoginPage and Hive JWT.
class AuthTestBypassNotifier extends AuthNotifier {
  @override
  AuthState build() => kAuthBypassState;

  @override
  Future<(String?, String)> login({
    required String username,
    required String password,
  }) async =>
      (null, kAuthBypassState.email);

  @override
  Future<void> logout() async {}
}

List<Override> get authTestBypassOverrides => [
      authNotifierProvider.overrideWith(AuthTestBypassNotifier.new),
    ];
