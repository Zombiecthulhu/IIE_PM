import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/features/project/tabs/contacts_tab.dart';
import 'package:iie_pm/features/project/tabs/details_tab.dart';
import 'package:iie_pm/features/project/tabs/documents_tab.dart';
import 'package:iie_pm/features/project/tabs/files_photos_tab.dart';
import 'package:iie_pm/features/project/tabs/financial_tab.dart';
import 'package:iie_pm/features/project/tabs/reports_tab.dart';
import 'package:iie_pm/features/project/tabs/schedule_of_values_tab.dart';
import 'package:iie_pm/features/project/tabs/schedule_tab.dart';
import 'package:iie_pm/features/project/tabs/summary_tab.dart';
import 'package:iie_pm/features/project/tabs/time_tab.dart';
import 'package:iie_pm/features/project/tabs/tools_tab.dart';
import 'package:iie_pm/models/calendar_event.dart';
import 'package:iie_pm/models/contact.dart';
import 'package:iie_pm/models/daily_report.dart';
import 'package:iie_pm/models/document.dart';
import 'package:iie_pm/models/document_folder.dart';
import 'package:iie_pm/models/quote.dart';
import 'package:iie_pm/models/punchlist_item.dart';
import 'package:iie_pm/models/time_entry_line.dart';
import 'package:iie_pm/state/project_data_providers.dart';

import 'auth_role_overrides.dart';
import 'auth_test_bypass.dart';
import 'test_helpers.dart';

void main() {
  group('SummaryTab (no provider needed)', () {
    testWidgets('renders the project header and section cards', (tester) async {
      await pumpHarness(
        tester,
        SummaryTab(project: mkProject()),
        overrides: [
          ...authTestBypassOverrides,
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Knots Return System'), findsWidgets);
      expect(find.text('BCI-5005'), findsWidgets);
      expect(find.text('Project Info'), findsOneWidget);
      expect(find.text('Financial'), findsOneWidget);
      expect(find.text('Schedule & Hours'), findsOneWidget);
      expect(find.text('Logged Hours'), findsOneWidget);
      expect(find.text('1120'), findsWidgets);
    });

    testWidgets('hides financial card for foreman', (tester) async {
      await pumpHarness(
        tester,
        SummaryTab(project: mkProject(workOrder: 'WO-9912')),
        overrides: [
          ...authOverridesForRole('Foreman'),
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Financial'), findsNothing);
      expect(find.text('Contract Amount'), findsNothing);
      expect(find.text('Schedule & Hours'), findsOneWidget);
      expect(find.text('Logged Hours'), findsOneWidget);
      expect(find.text('IBEW 508'), findsNothing);
      expect(find.text('WO-9912'), findsOneWidget);
    });
  });

  group('DetailsTab', () {
    testWidgets('renders 5 section cards even with empty optional fields', (
      tester,
    ) async {
      await pumpHarness(
        tester,
        DetailsTab(project: mkProject()),
        overrides: [
          ...authTestBypassOverrides,
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Identity'), findsOneWidget);
      expect(find.text('Schedule & Hours'), findsOneWidget);
      expect(find.text('Financial'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
      expect(find.text('Flags'), findsOneWidget);
      expect(find.text('Photos'), findsOneWidget);
      expect(find.text('IBEW 508'), findsOneWidget);
      expect(find.text('No photos attached.'), findsOneWidget);
    });

    testWidgets('hides financial section for foreman', (tester) async {
      await pumpHarness(
        tester,
        DetailsTab(project: mkProject(workOrder: 'WO-9912')),
        overrides: [
          ...authOverridesForRole('Foreman'),
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Financial'), findsNothing);
      expect(find.text('Contract Amount'), findsNothing);
      expect(find.text('Schedule & Hours'), findsOneWidget);
      expect(find.text('IBEW 508'), findsNothing);
      expect(find.text('Logged Hours'), findsOneWidget);
      expect(find.text('WO-9912'), findsOneWidget);
    });
  });

  group('DocumentsTab', () {
    testWidgets('shows empty state when repo returns []', (tester) async {
      await pumpHarness(
        tester,
        DocumentsTab(project: mkProject()),
        overrides: [
          documentsByProjectProvider(1).overrideWith((_) async => <Document>[]),
          foldersByProjectProvider(
            1,
          ).overrideWith((_) async => <DocumentFolder>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('No documents yet'), findsOneWidget);
      expect(find.text('Upload files'), findsOneWidget);
    });

    testWidgets('renders rows when repo returns documents', (tester) async {
      await pumpHarness(
        tester,
        DocumentsTab(project: mkProject()),
        overrides: [
          documentsByProjectProvider(1).overrideWith(
            (_) async => [
              Document(
                id: 1,
                title: 'Site Photo 1',
                files: const [],
                projectId: 1,
                category: 'Photos',
                description: '',
                isCoverPhoto: false,
                uploadedBy: 'John Jordan',
                uploadDate: '2026-04-15T10:00:00Z',
                folderId: 0,
                folderName: '',
              ),
              Document(
                id: 2,
                title: 'Drawing A1',
                files: const [],
                projectId: 1,
                category: 'Drawings',
                description: 'Main floor plan',
                isCoverPhoto: false,
                uploadedBy: 'Anthony White',
                uploadDate: '2026-04-12T08:00:00Z',
                folderId: 5,
                folderName: 'Issued for Construction',
              ),
            ],
          ),
          foldersByProjectProvider(1).overrideWith(
            (_) async => [
              DocumentFolder(
                id: 5,
                name: 'Issued for Construction',
                projectId: 1,
                parentId: 0,
              ),
            ],
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Site Photo 1'), findsOneWidget);
      expect(find.text('Drawing A1'), findsOneWidget);
      expect(find.textContaining('Issued for Construction'), findsWidgets);
    });
  });

  group('TimeTab', () {
    testWidgets('shows empty state when no entries', (tester) async {
      await pumpHarness(
        tester,
        TimeTab(project: mkProject()),
        overrides: [
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('No time charged to this project yet'), findsOneWidget);
    });

    testWidgets('renders KPI strip and entries grouped by week', (
      tester,
    ) async {
      await pumpHarness(
        tester,
        TimeTab(project: mkProject()),
        overrides: [
          timeByProjectProvider(1).overrideWith(
            (_) async => [
              const TimeEntryLine(
                id: 1,
                name: 'A',
                dailyTimeSheetId: 1,
                employeeId: 100,
                employeeName: 'John Jordan',
                projectId: 1,
                projectNumber: 'BCI-5005',
                regularHours: 8,
                overtimeHours: 2,
                totalHours: 10,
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
      expect(find.text('Regular Hours'), findsOneWidget);
      expect(find.text('Overtime Hours'), findsOneWidget);
      expect(find.text('Total Hours'), findsOneWidget);
      expect(find.text('Remaining Hours'), findsOneWidget);
      expect(find.text('1110'), findsOneWidget);
      expect(find.text('John Jordan'), findsOneWidget);
    });
  });

  group('FilesPhotosTab', () {
    testWidgets('empty state when no docs and no project photos', (
      tester,
    ) async {
      await pumpHarness(
        tester,
        FilesPhotosTab(project: mkProject()),
        overrides: [
          documentsByProjectProvider(1).overrideWith((_) async => <Document>[]),
          foldersByProjectProvider(
            1,
          ).overrideWith((_) async => <DocumentFolder>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('No photos for this project yet'), findsOneWidget);
    });
  });

  group('ContactsTab', () {
    testWidgets('empty state when client has no contacts', (tester) async {
      await pumpHarness(
        tester,
        ContactsTab(project: mkProject(contactId: 0)),
        overrides: [
          contactsByCompanyProvider(100).overrideWith((_) async => <Contact>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('No contacts found'), findsOneWidget);
    });

    testWidgets('renders contact rows for the project Company', (tester) async {
      await pumpHarness(
        tester,
        ContactsTab(project: mkProject(contactId: 0)),
        overrides: [
          contactsByCompanyProvider(100).overrideWith(
            (_) async => [
              const Contact(
                id: 11,
                name: 'Mel James',
                firstName: 'Mel',
                lastName: 'James',
                companyId: 100,
                companyName: 'Georgia Pacific Brunswick Cellulose',
                phone: '912-555-1234',
                email: 'mel.james@example.com',
                active: true,
              ),
            ],
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Mel James'), findsWidgets);
      expect(find.text('mel.james@example.com'), findsOneWidget);
    });
  });

  group('ScheduleTab', () {
    testWidgets('explicit empty state for projects with no events', (
      tester,
    ) async {
      await pumpHarness(
        tester,
        ScheduleTab(project: mkProject()),
        overrides: [
          calendarByProjectProvider(
            1,
          ).overrideWith((_) async => <CalendarEvent>[]),
          punchlistByProjectProvider(
            1,
          ).overrideWith((_) async => <PunchlistItem>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('No scheduled events for this project'), findsOneWidget);
    });

    testWidgets('renders past + upcoming events', (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      String iso(DateTime d) =>
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

      await pumpHarness(
        tester,
        ScheduleTab(project: mkProject()),
        overrides: [
          calendarByProjectProvider(1).overrideWith(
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
              const CalendarEvent(
                id: 2,
                title: 'Kickoff meeting',
                date: '2025-10-22',
                endDate: '',
                time: '',
                eventType: 'Meeting',
                projectId: 1,
                description: 'Pre-mob meeting',
                createdBy: 'John Jordan',
              ),
            ],
          ),
          punchlistByProjectProvider(
            1,
          ).overrideWith((_) async => <PunchlistItem>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Past'), findsOneWidget);
      expect(find.text('Site walk'), findsOneWidget);
      expect(find.text('Kickoff meeting'), findsOneWidget);
    });

    testWidgets('shows punchlist due section for open due items', (
      tester,
    ) async {
      await pumpHarness(
        tester,
        ScheduleTab(project: mkProject()),
        overrides: [
          calendarByProjectProvider(
            1,
          ).overrideWith((_) async => <CalendarEvent>[]),
          punchlistByProjectProvider(1).overrideWith(
            (_) async => const [
              PunchlistItem(
                id: 1,
                title: 'Seal conduit penetration',
                projectId: 1,
                status: 'Open',
                priority: 'High',
                assignedTo: 'John Jordan',
                location: 'MCC room',
                description: '',
                dueDate: '2026-05-22',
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
      expect(find.text('Punchlist Due'), findsOneWidget);
      expect(find.text('Seal conduit penetration'), findsOneWidget);
    });
  });

  group('ReportsTab', () {
    testWidgets('empty state when no reports', (tester) async {
      await pumpHarness(
        tester,
        ReportsTab(project: mkProject()),
        overrides: [
          reportsByProjectProvider(
            1,
          ).overrideWith((_) async => <DailyReport>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('No daily reports submitted yet'), findsOneWidget);
    });

    testWidgets('renders daily report cards', (tester) async {
      await pumpHarness(
        tester,
        ReportsTab(project: mkProject()),
        overrides: [
          reportsByProjectProvider(1).overrideWith(
            (_) async => [
              const DailyReport(
                id: 1,
                date: '2026-04-15',
                projectId: 1,
                weather: 'Clear',
                temperature: '72°F',
                workPerformed: 'Pulled cable to MCC-2',
                equipmentUsed: 'Boom lift',
                materialDelivered: '',
                manpower: 4,
                crew: ['John Jordan', 'Mel James'],
                visitors: '',
                safetyIncidents: '',
                delays: '',
                workHours: '7-15',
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
      expect(find.textContaining('on site'), findsOneWidget);
    });
  });

  group('FinancialTab', () {
    testWidgets('shows contract summary and "no quotes" message', (
      tester,
    ) async {
      await pumpHarness(
        tester,
        FinancialTab(project: mkProject()),
        overrides: [
          quotesByProjectProvider(1).overrideWith((_) async => <Quote>[]),
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Contract Summary'), findsOneWidget);
      expect(find.text('Quotes & Bids'), findsOneWidget);
      expect(find.text('No quotes linked to this project.'), findsOneWidget);
    });

    testWidgets('renders quote rows + awarded total', (tester) async {
      await pumpHarness(
        tester,
        FinancialTab(project: mkProject()),
        overrides: [
          quotesByProjectProvider(1).overrideWith(
            (_) async => [
              const Quote(
                id: 1,
                quoteNumber: '2385',
                customer: 'Georgia Pacific Brunswick Cellulose',
                awarded: true,
                date: '2026-04-01',
                contacts: [],
                description: 'Knots Return System',
                quoteTypes: ['Lump Sum'],
                quoteTotal: 7058,
                quoteAttachments: [],
                poAttachments: [],
                jobIds: [1],
                changeOrders: [],
                notes: '',
                bidDocuments: [],
                bidMeeting: '',
                bidDueDate: '',
                status: 'Submitted',
              ),
            ],
          ),
          timeByProjectProvider(1).overrideWith((_) async => <TimeEntryLine>[]),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('2385'), findsOneWidget);
      expect(find.text('Awarded'), findsOneWidget);
      expect(find.textContaining('1 awarded'), findsOneWidget);
    });
  });

  group('ToolsTab', () {
    testWidgets('shows hub with toolbox talks tool', (tester) async {
      await pumpHarness(tester, ToolsTab(project: mkProject()));
      await tester.pumpAndSettle();
      expect(find.text('Tools'), findsOneWidget);
      expect(find.text('Toolbox Talks'), findsOneWidget);
    });
  });

  group('ScheduleOfValuesTab', () {
    testWidgets('renders the Coming Soon placeholder', (tester) async {
      await pumpHarness(tester, ScheduleOfValuesTab(project: mkProject()));
      expect(find.text('COMING SOON'), findsOneWidget);
    });
  });
}
