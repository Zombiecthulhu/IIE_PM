import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/modules/timekeeping/time_verification.dart';
import 'package:iie_pm/models/field_sign_in.dart';
import 'package:iie_pm/models/time_entry_line.dart';
import 'package:iie_pm/state/timekeeping_permissions.dart';

void main() {
  group('buildTimeVerifyRows', () {
    test('flags missing sign-in when hours exist', () {
      final rows = buildTimeVerifyRows(
        signIns: const [],
        lines: [
          TimeEntryLine(
            id: 1,
            name: 'x',
            dailyTimeSheetId: 1,
            employeeId: 10,
            employeeName: 'Alex',
            projectId: 7,
            projectNumber: 'BCI-1',
            regularHours: 8,
            overtimeHours: 0,
            totalHours: 8,
            notes: '',
            date: '2026-05-01',
            foreman: 'F',
            isAbsent: false,
          ),
        ],
      );
      expect(rows, hasLength(1));
      expect(rows.single.status, TimeVerifyStatus.missingSignIn);
    });

    test('flags missing hours when sign-in only', () {
      final rows = buildTimeVerifyRows(
        signIns: [
          const FieldSignIn(
            id: 1,
            employeeId: 10,
            employeeName: 'Alex',
            date: '2026-05-01',
            signedInAt: '2026-05-01T07:00:00Z',
            signedOutAt: '',
            recordedById: 0,
            notes: '',
            dailyTimeSheetId: 0,
          ),
        ],
        lines: const [],
      );
      expect(rows.single.status, TimeVerifyStatus.missingHours);
    });

    test('ok when sign-in and hours match', () {
      final rows = buildTimeVerifyRows(
        signIns: [
          const FieldSignIn(
            id: 1,
            employeeId: 10,
            employeeName: 'Alex',
            date: '2026-05-01',
            signedInAt: '2026-05-01T07:00:00Z',
            signedOutAt: '2026-05-01T15:00:00Z',
            recordedById: 0,
            notes: '',
            dailyTimeSheetId: 0,
          ),
        ],
        lines: [
          TimeEntryLine(
            id: 1,
            name: 'x',
            dailyTimeSheetId: 1,
            employeeId: 10,
            employeeName: 'Alex',
            projectId: 7,
            projectNumber: 'BCI-1',
            regularHours: 8,
            overtimeHours: 0,
            totalHours: 8,
            notes: '',
            date: '2026-05-01',
            foreman: 'F',
            isAbsent: false,
          ),
        ],
      );
      expect(rows.single.status, TimeVerifyStatus.ok);
    });

    test('flags OT without sign-in', () {
      final rows = buildTimeVerifyRows(
        signIns: const [],
        lines: [
          TimeEntryLine(
            id: 1,
            name: 'x',
            dailyTimeSheetId: 1,
            employeeId: 10,
            employeeName: 'Alex',
            projectId: 7,
            projectNumber: 'BCI-1',
            regularHours: 0,
            overtimeHours: 2,
            totalHours: 2,
            notes: '',
            date: '2026-05-01',
            foreman: 'F',
            isAbsent: false,
          ),
        ],
      );
      expect(rows.single.status, TimeVerifyStatus.otWithoutSignIn);
    });
  });

  group('buildPayrollPrepSummary', () {
    test('aggregates employee totals', () {
      final rows = buildTimeVerifyRows(
        signIns: const [],
        lines: [
          TimeEntryLine(
            id: 1,
            name: 'x',
            dailyTimeSheetId: 1,
            employeeId: 10,
            employeeName: 'Alex',
            projectId: 7,
            projectNumber: 'BCI-1',
            regularHours: 8,
            overtimeHours: 1,
            totalHours: 9,
            notes: '',
            date: '2026-05-01',
            foreman: 'F',
            isAbsent: false,
          ),
        ],
      );
      final summary = buildPayrollPrepSummary(rows);
      expect(summary.totalReg, 8);
      expect(summary.totalOt, 1);
      expect(summary.byEmployee.single.employeeName, 'Alex');
    });
  });

  group('timekeepingTabsForRole', () {
    test('journeyman sees kiosk only', () {
      expect(timekeepingTabsForRole('Journeyman'), [TimekeepingTab.kiosk]);
    });

    test('foreman sees manage tabs', () {
      final tabs = timekeepingTabsForRole('Foreman');
      expect(tabs, contains(TimekeepingTab.timesheet));
      expect(tabs, isNot(contains(TimekeepingTab.timeReports)));
    });

    test('office admin sees time reports', () {
      expect(
        timekeepingTabsForRole('Office Admin'),
        contains(TimekeepingTab.timeReports),
      );
    });
  });
}
