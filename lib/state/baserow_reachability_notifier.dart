import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/baserow_connectivity.dart';
import 'auth_session_notifier.dart';
import 'auth_state.dart';

enum ReachPhase {
  unknown,
  checking,
  online,
  offline,
}

final class ReachabilityState {
  const ReachabilityState({
    required this.phase,
    this.detail,
    this.lastChecked,
  });

  final ReachPhase phase;
  final String? detail;
  final DateTime? lastChecked;

  static const unknown = ReachabilityState(phase: ReachPhase.unknown);
}

final baserowReachabilityProvider =
    NotifierProvider<BaserowReachabilityNotifier, ReachabilityState>(
  BaserowReachabilityNotifier.new,
);

class BaserowReachabilityNotifier extends Notifier<ReachabilityState> {
  Timer? _periodic;

  @override
  ReachabilityState build() {
    ref.onDispose(() => _periodic?.cancel());
    ref.listen<AuthState>(
      authNotifierProvider,
      (previous, next) =>
          Future<void>.delayed(Duration.zero, checkNow),
    );
    Future<void>.delayed(Duration.zero, checkNow);
    _periodic = Timer.periodic(const Duration(seconds: 60), (_) => checkNow());
    return ReachabilityState.unknown;
  }

  Future<void> checkNow() async {
    final auth = ref.read(authNotifierProvider);
    if (auth.kind == AuthKind.testBypass) {
      state = ReachabilityState(
        phase: ReachPhase.online,
        lastChecked: DateTime.now(),
      );
      return;
    }

    final header = auth.authorizationHeader;
    state = ReachabilityState(
      phase: ReachPhase.checking,
      detail: state.detail,
      lastChecked: state.lastChecked,
    );
    final ping = await pingBaserow(authorizationHeader: header);
    final online = ping.receivedResponse;
    final detail = !online && ping.hadConnectionFailure
        ? 'No API response (${ping.errorMessage ?? 'connection'})'
        : ping.statusCode != null && ping.statusCode! >= 500
            ? 'Server error (${ping.statusCode})'
            : null;
    state = ReachabilityState(
      phase: online ? ReachPhase.online : ReachPhase.offline,
      detail: detail,
      lastChecked: DateTime.now(),
    );
  }
}
