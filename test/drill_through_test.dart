import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/data/projects_repository.dart';
import 'package:iie_pm/features/modules/calendar_page.dart';
import 'package:iie_pm/features/modules/time_cards_page.dart';
import 'package:iie_pm/models/calendar_event.dart';
import 'package:iie_pm/models/time_entry_line.dart';
import 'package:iie_pm/state/active_project_provider.dart';
import 'package:iie_pm/state/active_tab_provider.dart';
import 'package:iie_pm/state/cross_project_providers.dart';

import 'test_helpers.dart';
import 'auth_test_bypass.dart';

ProviderContainer _container(WidgetTester tester) {
  return ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
    listen: false,
  );
}

void main() {
  testWidgets('Time Cards row activates the project at the Time tab',
      (tester) async {
    final p = mkProject(
      id: 7,
      projectNumber: 'BCI-5005',
      name: 'Knots Return',
    );
    final fake = FakeProjectsRepo([p]);

    await pumpHarness(
      tester,
      const TimeCardsPage(),
      overrides: [
        ...authTestBypassOverrides,
        projectsRepositoryProvider.overrideWithValue(fake),
        allTimeEntriesProvider.overrideWith((_) async => [
              const TimeEntryLine(
                id: 1,
                name: 'A',
                dailyTimeSheetId: 1,
                employeeId: 100,
                employeeName: 'John Jordan',
                projectId: 7,
                projectNumber: 'BCI-5005',
                regularHours: 8,
                overtimeHours: 0,
                totalHours: 8,
                notes: '',
                date: '2026-04-15',
                foreman: 'Anthony White',
                isAbsent: false,
              ),
            ]),
      ],
    );
    await tester.pumpAndSettle();

    final container = _container(tester);
    expect(container.read(activeProjectProvider), isNull);

    await tester.tap(find.text('John Jordan'));
    await tester.pump();

    expect(container.read(activeProjectProvider)?.id, 7);
    expect(container.read(activeTabProvider), ProjectTab.time);
  });

  testWidgets(
      'Calendar event row activates the project at the Schedule tab',
      (tester) async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    String iso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final p = mkProject(id: 11, projectNumber: '25-50', name: 'Outage Prep');
    final fake = FakeProjectsRepo([p]);

    await pumpHarness(
      tester,
      const CalendarPage(),
      overrides: [
        ...authTestBypassOverrides,
        projectsRepositoryProvider.overrideWithValue(fake),
        allCalendarEventsProvider.overrideWith((_) async => [
              CalendarEvent(
                id: 1,
                title: 'Pre-outage walk',
                date: iso(tomorrow),
                endDate: '',
                time: '07:00 AM',
                eventType: 'Inspection',
                projectId: 11,
                description: '',
                createdBy: 'John Jordan',
              ),
            ]),
      ],
    );
    await tester.pumpAndSettle();

    final container = _container(tester);
    expect(container.read(activeProjectProvider), isNull);

    await tester.tap(find.text('Pre-outage walk'));
    await tester.pump();

    expect(container.read(activeProjectProvider)?.id, 11);
    expect(container.read(activeTabProvider), ProjectTab.schedule);
  });
}
