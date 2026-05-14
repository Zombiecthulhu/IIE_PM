import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/core/theme/app_theme.dart';
import 'package:iie_pm/data/projects_repository.dart';
import 'package:iie_pm/models/project.dart';

/// Build a Project with sensible defaults; pass kwargs to override.
Project mkProject({
  int id = 1,
  String projectNumber = 'BCI-5005',
  String name = 'Knots Return System',
  List<String> client = const ['Georgia Pacific Brunswick Cellulose'],
  int clientId = 100,
  String status = 'Active',
  String startDate = '2025-10-22',
  String targetCompletionDate = '2025-11-20',
  List<String> projectManager = const ['John Jordan'],
  int pmId = 200,
  num budgetedHours = 1120,
  num actualHours = 900,
  String description = '',
  List<String> contact = const ['Mel James'],
  int contactId = 300,
  String contractType = 'T&M',
  String contractAmount = '500220.02',
  bool hasMaterial = true,
  String purchaseOrder = '03169985',
  String city = 'Brunswick',
  String state = 'Georgia',
  String workOrder = '',
  String payscale = 'IBEW 508',
  List<int> quoteIds = const [],
  bool hasOutageWork = true,
  bool hasJobFolder = true,
}) {
  return Project(
    id: id,
    projectNumber: projectNumber,
    name: name,
    client: client,
    clientId: clientId,
    status: status,
    startDate: startDate,
    targetCompletionDate: targetCompletionDate,
    projectManager: projectManager,
    pmId: pmId,
    budgetedHours: budgetedHours,
    actualHours: actualHours,
    description: description,
    contact: contact,
    contactId: contactId,
    contractType: contractType,
    contractAmount: contractAmount,
    hasMaterial: hasMaterial,
    purchaseOrder: purchaseOrder,
    city: city,
    state: state,
    workOrder: workOrder,
    payscale: payscale,
    quoteIds: quoteIds,
    hasOutageWork: hasOutageWork,
    hasJobFolder: hasJobFolder,
    photos: const [],
  );
}

class FakeProjectsRepo implements ProjectsRepository {
  FakeProjectsRepo(this.projects);
  final List<Project> projects;
  @override
  Future<List<Project>> fetchProjects() async => projects;
}

/// Pump a single child widget inside a sized MaterialApp + ProviderScope.
Future<void> pumpHarness(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  Size size = const Size(1280, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
}
