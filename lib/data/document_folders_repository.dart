import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/document.dart';
import '../models/document_folder.dart';
import 'baserow_client.dart';

final documentFoldersRepositoryProvider = Provider<DocumentFoldersRepository>(
  (ref) => DocumentFoldersRepository(ref.watch(baserowClientProvider)),
);

/// Thrown when folder delete/reparent preconditions fail.
class FolderOperationException implements Exception {
  FolderOperationException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DocumentFoldersRepository {
  DocumentFoldersRepository(this._client);
  final BaserowClient _client;

  static String get _endpoint =>
      AppConstants.tableRowsEndpoint(AppConstants.documentFoldersTableId);

  Future<List<DocumentFolder>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      _endpoint,
      query: {
        'filter__Project__link_row_has': '$projectId',
        'order_by': 'Name',
      },
    );
    return rows.map(DocumentFolder.fromJson).toList();
  }

  Future<DocumentFolder> create({
    required int projectId,
    required String name,
    int? parentId,
  }) async {
    final body = <String, dynamic>{
      'Name': name.trim(),
      'Project': [projectId],
      if (parentId != null && parentId > 0) 'Parent': [parentId],
    };
    final created = await _client.createRow(_endpoint, body);
    return DocumentFolder.fromJson(created);
  }

  Future<DocumentFolder> updateName({
    required int folderId,
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw FolderOperationException('Folder name cannot be empty.');
    }
    final updated = await _client.updateRow(
      _endpoint,
      folderId,
      {'Name': trimmed},
    );
    return DocumentFolder.fromJson(updated);
  }

  Future<DocumentFolder> updateParent({
    required int folderId,
    required List<DocumentFolder> allFolders,
    int? parentId,
  }) async {
    final pid = parentId ?? 0;
    if (pid == folderId) {
      throw FolderOperationException('A folder cannot be its own parent.');
    }
    if (pid > 0) {
      final subtree = allFolders.subtreeFolderIds(folderId);
      if (subtree.contains(pid)) {
        throw FolderOperationException(
          'Cannot move a folder into its own subfolder.',
        );
      }
    }
    final body = <String, dynamic>{
      if (pid > 0) 'Parent': [pid] else 'Parent': <int>[],
    };
    final updated = await _client.updateRow(_endpoint, folderId, body);
    return DocumentFolder.fromJson(updated);
  }

  /// Deletes an empty leaf folder. Throws if children or documents exist.
  Future<void> delete({
    required int folderId,
    required List<DocumentFolder> allFolders,
    required List<Document> documents,
  }) async {
    final childCount = allFolders.where((f) => f.parentId == folderId).length;
    if (childCount > 0) {
      throw FolderOperationException(
        'Remove or move subfolders first ($childCount nested).',
      );
    }
    final docCount = documents.where((d) => d.folderId == folderId).length;
    if (docCount > 0) {
      throw FolderOperationException(
        'Move or remove $docCount file(s) in this folder first.',
      );
    }
    await _client.deleteRow(_endpoint, folderId);
  }
}
