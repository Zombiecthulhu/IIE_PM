import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/modules/timekeeping/time_verification.dart';
import 'package:iie_pm/models/field_sign_in.dart';
import 'package:iie_pm/models/time_entry_line.dart';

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
          FieldSignIn(
            id: 1,
            employeeId: 10,
            employeeName: 'Alex',
            date: '2026-05-01',
            signedInAt: '2026-05-01T07:00:00',
            signedOutAt: '',
            recordedById: 0,
            notes: '',
            dailyTimeSheetId: 0,
            signature: '',
          ),
        ],
        lines: const [],
      );
      expect(rows.single.status, TimeVerifyStatus.missingHours);
    });

    test('ok when sign-in and hours match', () {
      final rows = buildTimeVerifyRows(
        signIns: [
          FieldSignIn(
            id: 1,
            employeeId: 10,
            employeeName: 'Alex',
            date: '2026-05-01',
            signedInAt: '2026-05-01T07:00:00',
            signedOutAt: '',
            recordedById: 0,
            notes: '',
            dailyTimeSheetId: 0,
            signature: '',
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
  });
}
