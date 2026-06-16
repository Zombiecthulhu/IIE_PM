import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/data/daily_reports_repository.dart';
import 'package:iie_pm/data/weather_repository.dart';
import 'package:iie_pm/features/modules/timekeeping/field_sign_in_support.dart';
import 'package:iie_pm/features/project/widgets/daily_report_form.dart';
import 'package:iie_pm/models/daily_report.dart';
import 'package:iie_pm/models/employee.dart';
import 'package:iie_pm/models/weather.dart';
import 'package:iie_pm/state/cross_project_providers.dart';
import 'package:iie_pm/state/project_data_providers.dart';

import 'auth_test_bypass.dart';
import 'test_helpers.dart';

class _FakeWeatherRepository extends WeatherRepository {
  _FakeWeatherRepository({this.location}) : super(dio: Dio());

  final WeatherLocation? location;

  @override
  Future<WeatherLocation?> searchProjectLocation({
    required String city,
    required String state,
  }) async =>
      location;

  @override
  Future<WeatherForecast> fetchForecast(WeatherLocation loc, {int days = 5}) async {
    return WeatherForecast(
      temperatureF: 78,
      apparentF: 80,
      humidity: 55,
      windMph: 8,
      weatherCode: 2,
      isDay: true,
      observedAt: DateTime.now(),
      daily: const [],
    );
  }
}

String _todayYmd() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-'
      '${n.month.toString().padLeft(2, '0')}-'
      '${n.day.toString().padLeft(2, '0')}';
}

List<Override> _formOverrides({
  required DailyReportsRepository repo,
  WeatherRepository? weather,
}) => [
      ...authTestBypassOverrides,
      dailyReportsRepositoryProvider.overrideWithValue(repo),
      allEmployeesProvider.overrideWith((_) async => const []),
      weatherRepositoryProvider.overrideWithValue(
        weather ?? _FakeWeatherRepository(),
      ),
      signInsForDateProvider(_todayYmd()).overrideWith((_) async => []),
    ];

class _FakeRepo implements DailyReportsRepository {
  _FakeRepo({this.shouldFail = false});
  bool shouldFail;
  final List<DailyReportInput> created = [];

  @override
  Future<DailyReport> create(DailyReportInput input) async {
    if (shouldFail) {
      throw Exception('Baserow rejected the row');
    }
    created.add(input);
    return DailyReport(
      id: 9001,
      date: input.date,
      projectId: input.projectId,
      weather: input.weather,
      temperature: input.temperature,
      workPerformed: input.workPerformed,
      equipmentUsed: input.equipmentUsed,
      materialDelivered: input.materialDelivered,
      manpower: input.manpower,
      crew: const [],
      visitors: input.visitors,
      safetyIncidents: input.safetyIncidents,
      delays: input.delays,
      workHours: input.workHours,
      percentComplete: input.percentComplete,
      submittedBy: '',
      notes: input.notes,
      createdOn: '',
      photos: const [],
    );
  }

  @override
  Future<List<DailyReport>> fetchByProject(int projectId) async => const [];
  @override
  Future<List<DailyReport>> fetchAll() async => const [];
}

void main() {
  group('DailyReportInput.toBaserowBody', () {
    test('omits empty optional strings and includes link rows as int lists',
        () {
      const input = DailyReportInput(
        projectId: 749,
        date: '2026-05-01',
        workPerformed: 'Pulled cable to MCC-2',
        manpower: 4,
        crewIds: [101, 102],
        percentComplete: 35,
        submittedById: 200,
      );
      final body = input.toBaserowBody();

      expect(body['Date'], '2026-05-01');
      expect(body['Project'], [749]);
      expect(body['Work Performed'], 'Pulled cable to MCC-2');
      expect(body['Manpower'], 4);
      expect(body['Crew'], [101, 102]);
      expect(body['Percent Complete'], 35);
      expect(body['Submitted By'], [200]);

      // Empty optional strings should not be sent at all.
      expect(body.containsKey('Weather'), isFalse);
      expect(body.containsKey('Notes'), isFalse);
      expect(body.containsKey('Visitors'), isFalse);
    });

    test('includes optional strings only when non-empty', () {
      const input = DailyReportInput(
        projectId: 1,
        date: '2026-05-01',
        weather: 'Clear',
        notes: 'All good',
      );
      final body = input.toBaserowBody();
      expect(body['Weather'], 'Clear');
      expect(body['Notes'], 'All good');
    });
  });

  group('DailyReportFormDialog', () {
    testWidgets('prefills weather from project location when geocoding succeeds',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: _formOverrides(
            repo: repo,
            weather: _FakeWeatherRepository(
              location: const WeatherLocation(
                name: 'Brunswick',
                admin1: 'Georgia',
                country: 'United States',
                latitude: 31.15,
                longitude: -81.5,
              ),
            ),
          ),
          child: MaterialApp(
            home: Scaffold(
              body: DailyReportFormDialog(
                project: mkProject(city: 'Brunswick', state: 'Georgia'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Partly cloudy'), findsOneWidget);
      expect(find.text('78°F'), findsOneWidget);
    });

    testWidgets('blocks submit when "Work Performed" is blank',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: _formOverrides(repo: repo),
          child: MaterialApp(
            home: Scaffold(
              body: DailyReportFormDialog(project: mkProject()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      await tester.pump();

      expect(find.text('Required'), findsOneWidget);
      expect(repo.created, isEmpty);
    });

    testWidgets(
        'submits a valid form, posts to repo, and pops the dialog with true',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeRepo();
      final project = mkProject(id: 749, projectNumber: 'BCI-5005');

      bool? popResult;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ..._formOverrides(repo: repo),
            allEmployeesProvider.overrideWith((_) async => [
                  const Employee(
                    id: 101,
                    name: 'Anthony White',
                    firstName: 'Anthony',
                    lastName: 'White',
                    role: 'Foreman',
                    email: '',
                    phone: '',
                    active: true,
                  ),
                ]),
            reportsByProjectProvider(749).overrideWith((_) async => const []),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        popResult = await DailyReportFormDialog.show(
                            context, project);
                      },
                      child: const Text('open'),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'What the crew did today'),
        'Demo work performed',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      await tester.pumpAndSettle();

      expect(repo.created, hasLength(1));
      expect(repo.created.first.workPerformed, 'Demo work performed');
      expect(repo.created.first.projectId, 749);
      expect(popResult, isTrue);
    });

    testWidgets('shows an inline error banner when the repo throws',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeRepo(shouldFail: true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: _formOverrides(repo: repo),
          child: MaterialApp(
            home: Scaffold(
              body: DailyReportFormDialog(project: mkProject()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'What the crew did today'),
        'Demo work performed',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Submit failed'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
    });
  });
}
