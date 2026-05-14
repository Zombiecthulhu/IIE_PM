import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/app.dart';
import 'package:iie_pm/data/projects_repository.dart';

import 'auth_test_bypass.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('Shell renders global nav, info bar, and dashboard',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: authTestBypassOverrides,
      child: const InmanApp(),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Select Project'), findsOneWidget);
    expect(find.text('Menu'), findsOneWidget);
    expect(find.text('Inman Industrial Electric'), findsWidgets);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('IIE'), findsOneWidget);
  });

  testWidgets('Selecting a project swaps body to Project Page with sidebar',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: 'BCI-5005', name: 'Knots Return System'),
      mkProject(id: 2, projectNumber: '25-125', name: 'Last Mile'),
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

    await tester.tap(find.text('Select Project'));
    await tester.pumpAndSettle();

    expect(find.textContaining('BCI-5005'), findsWidgets);
    expect(find.textContaining('Last Mile'), findsOneWidget);

    await tester.tap(find.textContaining('Knots Return System'));
    await tester.pumpAndSettle();

    expect(find.text('Knots Return System'), findsWidgets);
    expect(find.text('Summary'), findsWidgets);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Schedule of Values'), findsOneWidget);
    expect(find.text('Project Info'), findsOneWidget);
    expect(find.text('Financial'), findsWidgets);
  });

  testWidgets('Home icon clears active project and returns to Dashboard',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: 'BCI-5005', name: 'Knots Return System'),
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

    await tester.tap(find.text('Select Project'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Knots Return System'));
    await tester.pumpAndSettle();

    expect(find.text('Project Info'), findsOneWidget);

    await tester.tap(find.byTooltip('Home / Dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Project Info'), findsNothing);
  });
}
