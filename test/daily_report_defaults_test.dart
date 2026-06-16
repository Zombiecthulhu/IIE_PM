import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/project/widgets/daily_report_defaults.dart';
import 'package:iie_pm/models/employee.dart';
import 'package:iie_pm/models/field_sign_in.dart';
import 'package:iie_pm/models/weather.dart';
import 'package:iie_pm/state/auth_state.dart';

void main() {
  group('daily report defaults', () {
    test('default work hours is 7 AM to 5:30 PM', () {
      expect(defaultDailyReportWorkHours(), '7:00 AM - 5:30 PM');
    });

    test('crewIdsFromSignIns returns unique employee ids', () {
      const signs = [
        FieldSignIn(
          id: 1,
          employeeId: 10,
          employeeName: 'A',
          date: '2026-05-01',
          signedInAt: '',
          signedOutAt: '',
          recordedById: 0,
          notes: '',
          dailyTimeSheetId: 0,
        ),
        FieldSignIn(
          id: 2,
          employeeId: 20,
          employeeName: 'B',
          date: '2026-05-01',
          signedInAt: '',
          signedOutAt: '',
          recordedById: 0,
          notes: '',
          dailyTimeSheetId: 0,
        ),
        FieldSignIn(
          id: 3,
          employeeId: 10,
          employeeName: 'A',
          date: '2026-05-01',
          signedInAt: '',
          signedOutAt: '',
          recordedById: 0,
          notes: '',
          dailyTimeSheetId: 0,
        ),
      ];
      expect(crewIdsFromSignIns(signs), {10, 20});
    });

    test('employeeForAuth matches employee id first', () {
      const employees = [
        Employee(
          id: 42,
          name: 'John Jordan',
          firstName: 'John',
          lastName: 'Jordan',
          role: 'Foreman',
          email: 'john@example.com',
          phone: '',
          active: true,
        ),
      ];
      const auth = AuthState(
        kind: AuthKind.jwt,
        employeeId: 42,
        employeeName: 'Someone Else',
      );
      expect(employeeForAuth(auth, employees)?.id, 42);
    });

    test('pickLocationForProject prefers state when multiple cities share a name',
        () {
      const candidates = [
        WeatherLocation(
          name: 'Brunswick',
          admin1: 'Ohio',
          country: 'United States',
          latitude: 41.2,
          longitude: -81.8,
        ),
        WeatherLocation(
          name: 'Brunswick',
          admin1: 'Georgia',
          country: 'United States',
          latitude: 31.15,
          longitude: -81.49,
        ),
      ];
      final picked = pickLocationForProject(
        candidates: candidates,
        city: 'Brunswick',
        state: 'GA',
      );
      expect(picked?.admin1, 'Georgia');
    });
  });
}
