import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/modules/timekeeping/timekeeping_helpers.dart';
import 'package:iie_pm/models/employee.dart';
import 'package:iie_pm/models/time_attestation_question.dart';

void main() {
  group('employeeForTimeClockPin', () {
    const employees = [
      Employee(
        id: 1,
        name: 'Alex Smith',
        firstName: 'Alex',
        lastName: 'Smith',
        role: 'Journeyman',
        email: 'a@test.com',
        phone: '',
        active: true,
        timeClockPin: '1234',
      ),
      Employee(
        id: 2,
        name: 'Inactive',
        firstName: 'In',
        lastName: 'Active',
        role: 'Apprentice',
        email: 'i@test.com',
        phone: '',
        active: false,
        timeClockPin: '9999',
      ),
    ];

    test('matches active employee by 4-digit PIN', () {
      expect(employeeForTimeClockPin('1234', employees)?.id, 1);
    });

    test('ignores inactive employees', () {
      expect(employeeForTimeClockPin('9999', employees), isNull);
    });

    test('rejects wrong length', () {
      expect(employeeForTimeClockPin('123', employees), isNull);
    });
  });

  group('attestations', () {
    test('encode/decode round trip', () {
      final raw = encodeAttestations({10: true, 11: false});
      expect(decodeAttestations(raw), {10: true, 11: false});
    });

    test('required validation', () {
      const qs = [
        TimeAttestationQuestion(
          id: 1,
          question: 'Fit?',
          appliesTo: AttestationAppliesTo.signIn,
          required: true,
          active: true,
          sortOrder: 1,
        ),
      ];
      expect(attestationsPassRequired(qs, {1: true}), isTrue);
      expect(attestationsPassRequired(qs, {1: false}), isFalse);
    });
  });

  group('employeePinMatches', () {
    const emp = Employee(
      id: 1,
      name: 'Alex',
      firstName: 'Alex',
      lastName: 'Smith',
      role: 'Journeyman',
      email: 'a@test.com',
      phone: '',
      active: true,
      timeClockPin: '1234',
    );

    test('matches own PIN', () {
      expect(employeePinMatches(emp, '1234'), isTrue);
    });

    test('rejects wrong PIN', () {
      expect(employeePinMatches(emp, '5678'), isFalse);
    });
  });

  group('foremanForTimeClockPin', () {
    const employees = [
      Employee(
        id: 1,
        name: 'Foreman Bob',
        firstName: 'Bob',
        lastName: 'F',
        role: 'Foreman',
        email: 'b@test.com',
        phone: '',
        active: true,
        timeClockPin: '4321',
      ),
      Employee(
        id: 2,
        name: 'Alex',
        firstName: 'Alex',
        lastName: 'Smith',
        role: 'Journeyman',
        email: 'a@test.com',
        phone: '',
        active: true,
        timeClockPin: '1234',
      ),
    ];

    test('accepts foreman PIN', () {
      expect(foremanForTimeClockPin('4321', employees)?.id, 1);
    });

    test('rejects journeyman PIN', () {
      expect(foremanForTimeClockPin('1234', employees), isNull);
    });
  });

  group('RBAC helpers', () {
    test('foreman can manage', () {
      expect(canManageTimekeeping('Foreman'), isTrue);
      expect(canManageTimekeeping('Journeyman'), isFalse);
    });

    test('office can view payroll', () {
      expect(canViewPayrollReports('Office Admin'), isTrue);
      expect(canViewPayrollReports('Foreman'), isFalse);
    });
  });
}
