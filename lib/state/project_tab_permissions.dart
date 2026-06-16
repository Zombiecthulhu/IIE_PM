import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'active_tab_provider.dart';
import 'auth_session_notifier.dart';
import 'auth_state.dart';

/// Office Admin and Project Manager see contract/financial project data.
/// Foreman and field roles see hours and operational metrics only.
bool canViewProjectFinancials(AuthState auth) {
  switch (auth.kind) {
    case AuthKind.testBypass:
      return true;
    case AuthKind.anonymous:
      return false;
    case AuthKind.jwt:
    case AuthKind.authUsersTable:
      break;
  }

  final role = auth.employeeRole.trim();
  if (role.isEmpty || role.startsWith('Linked user')) return true;

  const officePm = {'Office Admin', 'Project Manager'};
  return officePm.contains(role);
}

/// Sidebar tabs visible for the current session.
Set<ProjectTab> allowedProjectTabs(AuthState auth) {
  final tabs = ProjectTab.values.toSet();
  if (canViewProjectFinancials(auth)) return tabs;
  return tabs
    ..remove(ProjectTab.financial)
    ..remove(ProjectTab.scheduleOfValues);
}

/// Returns [tab] when allowed, otherwise [ProjectTab.summary].
ProjectTab effectiveProjectTab(ProjectTab tab, AuthState auth) {
  final allowed = allowedProjectTabs(auth);
  return allowed.contains(tab) ? tab : ProjectTab.summary;
}

final canViewProjectFinancialsProvider = Provider<bool>(
  (ref) => canViewProjectFinancials(ref.watch(authNotifierProvider)),
);

final allowedProjectTabsProvider = Provider<Set<ProjectTab>>(
  (ref) => allowedProjectTabs(ref.watch(authNotifierProvider)),
);
