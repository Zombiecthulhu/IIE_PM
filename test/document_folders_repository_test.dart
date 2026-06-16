import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/data/baserow_client.dart';
import 'package:iie_pm/data/document_folders_repository.dart';
import 'package:iie_pm/models/document.dart';
import 'package:iie_pm/models/document_folder.dart';

import 'auth_test_bypass.dart';

void main() {
  late ProviderContainer container;
  late DocumentFoldersRepository repo;

  setUp(() {
    container = ProviderContainer(overrides: authTestBypassOverrides);
    repo = DocumentFoldersRepository(
      container.read(baserowClientProvider),
    );
  });

  tearDown(() => container.dispose());

  final folders = [
    const DocumentFolder(id: 1, name: 'Root', projectId: 1, parentId: 0),
    const DocumentFolder(id: 2, name: 'Child', projectId: 1, parentId: 1),
    const DocumentFolder(id: 3, name: 'Grandchild', projectId: 1, parentId: 2),
  ];

  group('DocumentFolderTree', () {
    test('subtreeFolderIds includes descendants', () {
      expect(folders.subtreeFolderIds(1), {1, 2, 3});
      expect(folders.subtreeFolderIds(2), {2, 3});
      expect(folders.subtreeFolderIds(3), {3});
    });
  });

  group('DocumentListScope', () {
    test('forFolderScope returns only direct folder files', () {
      const docs = [
        Document(
          id: 1,
          title: 'Root file',
          files: [],
          projectId: 1,
          category: 'Other',
          description: '',
          isCoverPhoto: false,
          uploadedBy: '',
          uploadDate: '',
          folderId: 1,
          folderName: '',
        ),
        Document(
          id: 2,
          title: 'Nested file',
          files: [],
          projectId: 1,
          category: 'Other',
          description: '',
          isCoverPhoto: false,
          uploadedBy: '',
          uploadDate: '',
          folderId: 2,
          folderName: '',
        ),
      ];
      expect(docs.forFolderScope(null), docs);
      expect(docs.forFolderScope(1).map((d) => d.id), [1]);
      expect(docs.forFolderScope(2).map((d) => d.id), [2]);
    });
  });

  group('DocumentFoldersRepository guards', () {
    test('updateName rejects empty name', () async {
      await expectLater(
        repo.updateName(folderId: 1, name: '   '),
        throwsA(isA<FolderOperationException>()),
      );
    });

    test('updateParent rejects self-parent', () async {
      await expectLater(
        repo.updateParent(folderId: 1, allFolders: folders, parentId: 1),
        throwsA(
          predicate<FolderOperationException>(
            (e) => e.message.contains('own parent'),
          ),
        ),
      );
    });

    test('updateParent rejects moving into own subtree', () async {
      await expectLater(
        repo.updateParent(folderId: 1, allFolders: folders, parentId: 3),
        throwsA(
          predicate<FolderOperationException>(
            (e) => e.message.contains('subfolder'),
          ),
        ),
      );
    });

    test('delete rejects folder with children', () async {
      await expectLater(
        repo.delete(folderId: 1, allFolders: folders, documents: const []),
        throwsA(
          predicate<FolderOperationException>(
            (e) => e.message.contains('subfolders'),
          ),
        ),
      );
    });

    test('delete rejects folder with documents', () async {
      const docs = [
        Document(
          id: 10,
          title: 'Spec',
          files: [],
          projectId: 1,
          category: 'Other',
          description: '',
          isCoverPhoto: false,
          uploadedBy: '',
          uploadDate: '',
          folderId: 3,
          folderName: 'Grandchild',
        ),
      ];
      await expectLater(
        repo.delete(folderId: 3, allFolders: folders, documents: docs),
        throwsA(
          predicate<FolderOperationException>(
            (e) => e.message.contains('file'),
          ),
        ),
      );
    });
  });
}
