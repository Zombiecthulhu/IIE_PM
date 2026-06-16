import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/models/project_hours.dart';
import 'package:iie_pm/models/time_entry_line.dart';

void main() {
  group('projectHoursSummary', () {
    test('sums total hours from time entry lines', () {
      const lines = [
        TimeEntryLine(
          id: 1,
          name: 'a',
          dailyTimeSheetId: 1,
          employeeId: 1,
          employeeName: 'A',
          projectId: 1,
          projectNumber: 'J1',
          regularHours: 8,
          overtimeHours: 2,
          totalHours: 10,
          notes: '',
          date: '2026-05-01',
          foreman: 'F',
          isAbsent: false,
        ),
        TimeEntryLine(
          id: 2,
          name: 'b',
          dailyTimeSheetId: 1,
          employeeId: 2,
          employeeName: 'B',
          projectId: 1,
          projectNumber: 'J1',
          regularHours: 4,
          overtimeHours: 0,
          totalHours: 4,
          notes: '',
          date: '2026-05-02',
          foreman: 'F',
          isAbsent: false,
        ),
      ];

      final summary = projectHoursSummary(budgetedHours: 100, lines: lines);
      expect(summary.loggedHours, 14);
      expect(summary.remainingHours, 86);
      expect(summary.isOverBudget, isFalse);
    });

    test('remaining can go negative when over budget', () {
      final summary = projectHoursSummary(
        budgetedHours: 8,
        lines: const [
          TimeEntryLine(
            id: 1,
            name: 'a',
            dailyTimeSheetId: 1,
            employeeId: 1,
            employeeName: 'A',
            projectId: 1,
            projectNumber: 'J1',
            regularHours: 10,
            overtimeHours: 0,
            totalHours: 10,
            notes: '',
            date: '2026-05-01',
            foreman: 'F',
            isAbsent: false,
          ),
        ],
      );
      expect(summary.remainingHours, -2);
      expect(summary.isOverBudget, isTrue);
    });
  });
}
