import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/app.dart';
import 'package:iie_pm/data/projects_repository.dart';

import 'auth_test_bypass.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
      'Sidebar Back to Dashboard button clears the active project',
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

    // Open dialog, select project so the sidebar appears.
    await tester.tap(find.text('Select Project'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Knots Return System').first);
    await tester.pumpAndSettle();

    expect(find.text('Project Info'), findsOneWidget);
    expect(find.text('Back to Dashboard'), findsOneWidget);

    await tester.tap(find.text('Back to Dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Project Info'), findsNothing);
  });

  testWidgets('Select Project dialog sorts results by job # by default',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = FakeProjectsRepo([
      mkProject(id: 1, projectNumber: '25-125', name: 'Last Mile'),
      mkProject(id: 2, projectNumber: 'BCI-21', name: 'Knot Service'),
      mkProject(id: 3, projectNumber: 'BCI-5005', name: 'Knots Return System'),
      mkProject(id: 4, projectNumber: '25-50', name: 'Outage Prep'),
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

    // Toolbar shows the count and default sort
    expect(find.text('4 projects'), findsOneWidget);
    expect(find.text('Job # ↑'), findsOneWidget);

    // Confirm the order in the rendered list: 25-50, 25-125, BCI-21, BCI-5005.
    final rendered = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .where((s) =>
            s != null &&
            (s.startsWith('25-') || s.startsWith('BCI-')))
        .toList();
    expect(rendered, ['25-50', '25-125', 'BCI-21', 'BCI-5005']);
  });

  testWidgets('Status filter pill narrows the list', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = FakeProjectsRepo([
      mkProject(
          id: 1, projectNumber: '25-125', name: 'Last Mile', status: 'Active'),
      mkProject(
          id: 2,
          projectNumber: 'BCI-21',
          name: 'Knot Service',
          status: 'Quote/Bid'),
      mkProject(
          id: 3,
          projectNumber: 'BCI-5005',
          name: 'Knots Return System',
          status: 'Active'),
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

    // Pre-filter: 3 of 3 shown.
    expect(find.text('3 projects'), findsOneWidget);

    // Tap the Quote/Bid pill (the row containing the same status is also an
    // InkWell, so we target the first hit which is the toolbar pill).
    await tester.tap(find.widgetWithText(InkWell, 'Quote/Bid').first);
    await tester.pumpAndSettle();

    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.text('Knot Service'), findsOneWidget);
    expect(find.text('Last Mile'), findsNothing);
  });
}
