import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/modules/timekeeping/time_audit_helpers.dart';
import 'package:iie_pm/models/field_sign_in.dart';
import 'package:iie_pm/models/time_audit_log.dart';

void main() {
  group('auditDiffJson', () {
    test('includes only changed keys', () {
      final (before, after) = auditDiffJson(
        {'a': 1, 'b': 2},
        {'a': 1, 'b': 3},
      );
      expect(before, contains('"b":2'));
      expect(after, contains('"b":3'));
      expect(before.contains('"a"'), isFalse);
    });
  });

  group('signInAuditInput', () {
    test('builds create entry', () {
      const row = FieldSignIn(
        id: 99,
        employeeId: 10,
        employeeName: 'Alex',
        date: '2026-05-01',
        signedInAt: '2026-05-01T11:00:00Z',
        signedOutAt: '',
        recordedById: 5,
        notes: '',
        dailyTimeSheetId: 0,
      );
      final input = signInAuditInput(
        actorId: 5,
        action: TimeAuditAction.create,
        row: row,
      );
      expect(input.entity, TimeAuditEntity.signIn);
      expect(input.entityRowId, 99);
      expect(input.summary, contains('Alex'));
    });
  });
}
