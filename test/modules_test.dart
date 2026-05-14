import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/app.dart';
import 'package:iie_pm/data/projects_repository.dart';
import 'package:iie_pm/features/modules/all_projects_page.dart';
import 'package:iie_pm/features/modules/calendar_page.dart';
import 'package:iie_pm/features/modules/daily_logs_page.dart';
import 'package:iie_pm/features/modules/directory_page.dart';
import 'package:iie_pm/features/modules/files_photos_module_page.dart';
import 'package:iie_pm/features/modules/fleet_page.dart';
import 'package:iie_pm/features/modules/punchlist_module_page.dart';
import 'package:iie_pm/features/modules/time_cards_page.dart';
import 'package:iie_pm/features/modules/users_page.dart';
import 'package:iie_pm/models/calendar_event.dart';
import 'package:iie_pm/models/daily_report.dart';
import 'package:iie_pm/models/company.dart';
import 'package:iie_pm/models/contact.dart';
import 'package:iie_pm/models/document.dart';
import 'package:iie_pm/models/employee.dart';
import 'package:iie_pm/models/equipment.dart';
import 'package:iie_pm/models/fuel_card.dart';
import 'package:iie_pm/models/punchlist_item.dart';
import 'package:iie_pm/models/time_entry_line.dart';
import 'package:iie_pm/models/truck.dart';
import 'package:iie_pm/state/cross_project_providers.dart';

import 'auth_test_bypass.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'Menu → All Projects switches the body to the module page (and Home returns)',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final fake = FakeProjectsRepo([
        mkProject(id: 1, projectNumber: '25-50', name: 'Outage Prep'),
        mkProject(id: 2, projectNumber: 'BCI-5005', name: 'Knots Return'),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...authTestBypassOverrides,
            projectsRepositoryProvider.overrideWithValue(fake),
          ],
          child: const InmanApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Projects'));
      await tester.pumpAndSettle();

      expect(find.text('All Projects'), findsWidgets);
      expect(find.text('25-50'), findsOneWidget);
      expect(find.text('BCI-5005'), findsOneWidget);

      // Home button returns to dashboard.
      await tester.tap(find.byTooltip('Home / Dashboard'));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
    },
  );

  testWidgets('All Projects page filters by status', (tester) async {
    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: '25-50', name: 'A', status: 'Active'),
      mkProject(
        id: 2,
        projectNumber: 'BCI-5005',
        name: 'B',
        status: 'Quote/Bid',
      ),
    ]);
    await pumpHarness(
      tester,
      const AllProjectsPage(),
      overrides: [projectsRepositoryProvider.overrideWithValue(fake)],
    );
    await tester.pumpAndSettle();

    expect(find.text('2 projects'), findsOneWidget);
    await tester.tap(find.widgetWithText(InkWell, 'Quote/Bid').first);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgets('Directory page filters and switches tabs', (tester) async {
    await pumpHarness(
      tester,
      const DirectoryPage(),
      overrides: [
        allCompaniesProvider.overrideWith(
          (_) async => const [
            Company(
              id: 1,
              name: 'Acme Power',
              primaryContactId: 0,
              phone: '912-555-1000',
              billingAddress: '123 Main St',
              paymentTerms: [],
              active: true,
            ),
          ],
        ),
        allContactsProvider.overrideWith(
          (_) async => const [
            Contact(
              id: 1,
              name: 'Jane Doe',
              firstName: 'Jane',
              lastName: 'Doe',
              companyId: 1,
              companyName: 'Acme Power',
              phone: '912-555-1001',
              email: 'jane@acme.com',
              active: true,
            ),
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Acme Power'), findsOneWidget);
    expect(find.text('New Client'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'jane');
    await tester.pumpAndSettle();
    expect(find.text('No clients match your filter'), findsOneWidget);

    await tester.tap(find.text('Contacts'));
    await tester.pumpAndSettle();
    expect(find.text('Jane Doe'), findsOneWidget);
    expect(find.text('New Contact'), findsOneWidget);
  });

  testWidgets('Daily Logs renders cross-project reports with job # tag', (
    tester,
  ) async {
    final fake = FakeProjectsRepo([
      mkProject(id: 7, projectNumber: 'BCI-5005', name: 'Knots Return'),
    ]);

    await pumpHarness(
      tester,
      const DailyLogsPage(),
      overrides: [
        projectsRepositoryProvider.overrideWithValue(fake),
        allDailyReportsProvider.overrideWith(
          (_) async => [
            const DailyReport(
              id: 1,
              date: '2026-04-15',
              projectId: 7,
              weather: 'Clear',
              temperature: '72°F',
              workPerformed: 'Pulled cable to MCC-2',
              equipmentUsed: '',
              materialDelivered: '',
              manpower: 4,
              crew: [],
              visitors: '',
              safetyIncidents: '',
              delays: '',
              workHours: '',
              percentComplete: 35,
              submittedBy: 'Anthony White',
              notes: '',
              createdOn: '',
              photos: [],
            ),
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('Pulled cable to MCC-2'), findsOneWidget);
    expect(find.text('BCI-5005'), findsOneWidget);
  });

  testWidgets('Punchlist module groups items by project', (tester) async {
    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: '25-50', name: 'Outage Prep'),
      mkProject(id: 2, projectNumber: 'BCI-5005', name: 'Knots Return'),
    ]);
    await pumpHarness(
      tester,
      const PunchlistModulePage(),
      overrides: [
        projectsRepositoryProvider.overrideWithValue(fake),
        allPunchlistProvider.overrideWith(
          (_) async => const [
            PunchlistItem(
              id: 1,
              title: 'Install panel labels',
              projectId: 1,
              status: 'Open',
              priority: 'Medium',
              assignedTo: 'John Jordan',
              location: 'MCC room',
              description: '',
              dueDate: '2026-05-15',
              beforePhotos: [],
              afterPhotos: [],
              completedDate: '',
              createdBy: '',
            ),
            PunchlistItem(
              id: 2,
              title: 'Patch wall penetration',
              projectId: 2,
              status: 'In Progress',
              priority: 'High',
              assignedTo: 'Anthony White',
              location: 'Line 2',
              description: '',
              dueDate: '2026-05-16',
              beforePhotos: [],
              afterPhotos: [],
              completedDate: '',
              createdBy: '',
            ),
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Install panel labels'), findsOneWidget);
    expect(find.text('Patch wall penetration'), findsOneWidget);
    expect(find.textContaining('BCI-5005'), findsOneWidget);
    expect(find.textContaining('25-50'), findsOneWidget);
  });

  testWidgets('Time Cards renders KPI strip and grouped weekly table', (
    tester,
  ) async {
    final fake = FakeProjectsRepo([
      mkProject(id: 7, projectNumber: 'BCI-5005', name: 'Knots Return'),
    ]);
    await pumpHarness(
      tester,
      const TimeCardsPage(),
      overrides: [
        projectsRepositoryProvider.overrideWithValue(fake),
        allTimeEntriesProvider.overrideWith(
          (_) async => [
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
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Regular'), findsOneWidget);
    expect(find.text('Overtime'), findsOneWidget);
    expect(find.text('Total Hours'), findsOneWidget);
    expect(find.text('John Jordan'), findsOneWidget);
    expect(find.text('BCI-5005'), findsWidgets);
  });

  testWidgets('Calendar groups upcoming events by month', (tester) async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    String iso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: '25-50', name: 'Outage Prep'),
    ]);
    await pumpHarness(
      tester,
      const CalendarPage(),
      overrides: [
        projectsRepositoryProvider.overrideWithValue(fake),
        allCalendarEventsProvider.overrideWith(
          (_) async => [
            CalendarEvent(
              id: 1,
              title: 'Site walk',
              date: iso(tomorrow),
              endDate: '',
              time: '09:00 AM',
              eventType: 'Inspection',
              projectId: 1,
              description: '',
              createdBy: 'John Jordan',
            ),
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Site walk'), findsOneWidget);
    expect(find.text('25-50'), findsOneWidget);
  });

  testWidgets('Files & Photos shows the photos-only filter', (tester) async {
    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: '25-50', name: 'Outage Prep'),
    ]);
    await pumpHarness(
      tester,
      const FilesPhotosModulePage(),
      overrides: [
        projectsRepositoryProvider.overrideWithValue(fake),
        allDocumentsProvider.overrideWith((_) async => <Document>[]),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Files & Photos'), findsOneWidget);
    expect(find.text('Photos only'), findsOneWidget);
    expect(find.text('All files'), findsOneWidget);
  });

  testWidgets('Users page shows employees grouped by role', (tester) async {
    await pumpHarness(
      tester,
      const UsersPage(),
      overrides: [
        allEmployeesProvider.overrideWith(
          (_) async => [
            const Employee(
              id: 1,
              name: 'John Jordan',
              firstName: 'John',
              lastName: 'Jordan',
              role: 'Project Manager',
              email: 'jj@example.com',
              phone: '912-555-1234',
              active: true,
            ),
            const Employee(
              id: 2,
              name: 'Anthony White',
              firstName: 'Anthony',
              lastName: 'White',
              role: 'Foreman',
              email: 'aw@example.com',
              phone: '',
              active: true,
            ),
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();
    // 'Project Manager' appears twice: once as group header, once as the
    // user's role line beneath their name. Same for 'Foreman'.
    expect(find.text('Project Manager'), findsNWidgets(2));
    expect(find.text('Foreman'), findsNWidgets(2));
    expect(find.text('John Jordan'), findsOneWidget);
    expect(find.text('Anthony White'), findsOneWidget);
  });

  testWidgets(
    'Fleet page renders Trucks segment by default and switches to Equipment',
    (tester) async {
      await pumpHarness(
        tester,
        const FleetPage(),
        overrides: [
          allTrucksProvider.overrideWith(
            (_) async => [
              const Truck(
                id: 1,
                truckNumber: '101',
                yearMakeModel: '2024 Ford F-150',
                active: true,
                vin: '',
                tag: 'ABC-123',
                driver: 'Anthony White',
                financed: false,
                insuranceNumber: '',
                financer: '',
                balance: '',
                loanNumber: '',
              ),
            ],
          ),
          allEquipmentProvider.overrideWith(
            (_) async => [
              const Equipment(
                id: 1,
                name: 'Generator 5kW',
                make: 'Honda',
                model: 'EU5000',
                year: '2023',
                vin: '',
                color: 'Red',
                truckNumber: '101',
                uuid: '',
              ),
            ],
          ),
          allFuelCardsProvider.overrideWith((_) async => <FuelCard>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('101'), findsOneWidget);
      expect(find.text('2024 Ford F-150'), findsOneWidget);

      await tester.tap(find.text('Equipment'));
      await tester.pumpAndSettle();
      expect(find.text('Generator 5kW'), findsOneWidget);
      expect(find.text('Truck 101'), findsOneWidget);
    },
  );
}
