import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/features/project/widgets/folder_tree_nav.dart';
import 'package:iie_pm/models/document.dart';
import 'package:iie_pm/models/document_folder.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('ProjectFolderTree expands and collapses nested folders',
      (tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final folders = [
      const DocumentFolder(id: 1, name: 'Drawings', projectId: 1, parentId: 0),
      const DocumentFolder(id: 2, name: 'Rev A', projectId: 1, parentId: 1),
    ];
    var selected = 1;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ProjectFolderTree(
            project: mkProject(),
            folders: folders,
            documents: const <Document>[],
            selectedId: selected,
            onSelect: (id) => selected = id ?? 0,
            onNewFolder: () {},
            onDocumentDropped: (_, __) async {},
            startCollapsed: false,
          ),
        ),
      ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rev A'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.expand_more).first);
    await tester.pumpAndSettle();

    expect(find.text('Rev A'), findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_right).first);
    await tester.pumpAndSettle();

    expect(find.text('Rev A'), findsOneWidget);
  });
}
