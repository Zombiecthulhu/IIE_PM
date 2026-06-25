import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'active_module_provider.dart';
import 'auth_session_notifier.dart';
import 'auth_state.dart';

/// Which top-level menu modules the current session may open.
Set<AppModule> allowedModules(AuthState auth) {
  switch (auth.kind) {
    case AuthKind.testBypass:
      return AppModule.values.toSet();
    case AuthKind.anonymous:
      return {};
    case AuthKind.jwt:
    case AuthKind.authUsersTable:
      break;
  }

  final role = auth.employeeRole.trim();
  if (role.isEmpty || role.startsWith('Linked user')) {
    return AppModule.values.toSet();
  }

  const officePm = {'Office Admin', 'Project Manager'};
  if (officePm.contains(role)) return AppModule.values.toSet();

  if (role == 'Foreman') {
    return {
      AppModule.allProjects,
      AppModule.directory,
      AppModule.punchlist,
      AppModule.changeOrders,
      AppModule.timekeeping,
      AppModule.timeCards,
      AppModule.dailyLogs,
      AppModule.calendar,
      AppModule.filesPhotos,
      AppModule.fleet,
      AppModule.settings,
    };
  }

  if (role == 'Journeyman' ||
      role == 'Apprentice' ||
      role == 'Construction Worker') {
    return {
      AppModule.allProjects,
      AppModule.punchlist,
      AppModule.timekeeping,
      AppModule.timeCards,
      AppModule.calendar,
      AppModule.settings,
    };
  }

  return AppModule.values.toSet();
}

final allowedModulesProvider = Provider<Set<AppModule>>(
  (ref) => allowedModules(ref.watch(authNotifierProvider)),
);
