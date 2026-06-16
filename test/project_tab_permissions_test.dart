import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/state/active_tab_provider.dart';
import 'package:iie_pm/state/auth_state.dart';
import 'package:iie_pm/state/project_tab_permissions.dart';

AuthState _jwtRole(String role) => AuthState(
      kind: AuthKind.jwt,
      jwtAccess: 'test-token',
      employeeRole: role,
    );

void main() {
  group('canViewProjectFinancials', () {
    test('office admin and project manager can view', () {
      expect(canViewProjectFinancials(_jwtRole('Office Admin')), isTrue);
      expect(canViewProjectFinancials(_jwtRole('Project Manager')), isTrue);
    });

    test('foreman and field roles cannot view', () {
      for (final role in [
        'Foreman',
        'Journeyman',
        'Apprentice',
        'Construction Worker',
      ]) {
        expect(canViewProjectFinancials(_jwtRole(role)), isFalse,
            reason: role);
      }
    });

    test('test bypass can view', () {
      expect(
        canViewProjectFinancials(
          const AuthState.testBypass(employeeRole: 'Foreman'),
        ),
        isTrue,
      );
    });

    test('anonymous cannot view', () {
      expect(
        canViewProjectFinancials(const AuthState(kind: AuthKind.anonymous)),
        isFalse,
      );
    });

    test('empty or linked-user role defaults to full access', () {
      expect(canViewProjectFinancials(_jwtRole('')), isTrue);
      expect(
        canViewProjectFinancials(_jwtRole('Linked user (no employee row)')),
        isTrue,
      );
    });
  });

  group('allowedProjectTabs', () {
    test('office roles see all tabs including financial', () {
      final tabs = allowedProjectTabs(_jwtRole('Office Admin'));
      expect(tabs, contains(ProjectTab.financial));
      expect(tabs, contains(ProjectTab.scheduleOfValues));
      expect(tabs, contains(ProjectTab.time));
      expect(tabs.length, ProjectTab.values.length);
    });

    test('foreman sees time but not financial tabs', () {
      final tabs = allowedProjectTabs(_jwtRole('Foreman'));
      expect(tabs, contains(ProjectTab.summary));
      expect(tabs, contains(ProjectTab.time));
      expect(tabs, isNot(contains(ProjectTab.financial)));
      expect(tabs, isNot(contains(ProjectTab.scheduleOfValues)));
    });
  });

  group('effectiveProjectTab', () {
    test('redirects disallowed tabs to summary', () {
      final auth = _jwtRole('Foreman');
      expect(
        effectiveProjectTab(ProjectTab.financial, auth),
        ProjectTab.summary,
      );
      expect(
        effectiveProjectTab(ProjectTab.scheduleOfValues, auth),
        ProjectTab.summary,
      );
      expect(
        effectiveProjectTab(ProjectTab.time, auth),
        ProjectTab.time,
      );
    });
  });
}
