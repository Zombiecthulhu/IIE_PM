import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/document.dart';
import 'baserow_client.dart';

final documentsRepositoryProvider = Provider<DocumentsRepository>(
  (ref) => DocumentsRepository(ref.watch(baserowClientProvider)),
);

/// Editable fields for creating a Document row (780).
class DocumentInput {
  const DocumentInput({
    required this.title,
    required this.projectId,
    required this.files,
    this.category = 'Photos',
    this.description = '',
    this.isCoverPhoto = false,
    this.uploadedById,
    this.folderId,
  });

  final String title;
  final int projectId;
  final List<UploadedFile> files;
  final String category;
  final String description;
  final bool isCoverPhoto;
  final int? uploadedById;
  /// Baserow `Folder` link (783). Null or ≤0 = uncategorized at folder level.
  final int? folderId;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Title': title,
      'Project': [projectId],
      'File': files.map((f) => f.toFileFieldEntry()).toList(),
      if (category.isNotEmpty) 'Category': category,
      if (description.isNotEmpty) 'Description': description,
      'Is Cover Photo': isCoverPhoto,
      if (uploadedById != null) 'Uploaded By': [uploadedById],
      if (folderId != null && folderId! > 0) 'Folder': [folderId],
    };
  }
}

class DocumentsRepository {
  DocumentsRepository(this._client);
  final BaserowClient _client;

  Future<List<Document>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.documentsTableId),
      query: {
        'filter__Project__link_row_has': '$projectId',
        'order_by': '-Upload Date',
      },
    );
    return rows.map(Document.fromJson).toList();
  }

  /// All documents across projects, newest upload first. Capped at 200 rows
  /// for the cross-project Files & Photos page.
  Future<List<Document>> fetchAll({String? category}) async {
    final query = <String, dynamic>{
      'order_by': '-Upload Date',
      'size': 200,
    };
    if (category != null && category.isNotEmpty) {
      query['filter__Category__single_select_equal'] = category;
    }
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.documentsTableId),
      query: query,
    );
    return rows.map(Document.fromJson).toList();
  }

  /// Create a new Document row. The caller is expected to have already
  /// uploaded the binaries via [BaserowClient.uploadUserFile].
  Future<Document> create(DocumentInput input) async {
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.documentsTableId),
      input.toBaserowBody(),
    );
    return Document.fromJson(created);
  }

  /// Assign or clear the `Folder` link on a document row.
  Future<Document> setFolder({
    required int documentId,
    int? folderId,
  }) async {
    final fid = folderId;
    final body = <String, dynamic>{
      'Folder': (fid != null && fid > 0) ? [fid] : <int>[],
    };
    final updated = await _client.updateRow(
      AppConstants.tableRowsEndpoint(AppConstants.documentsTableId),
      documentId,
      body,
    );
    return Document.fromJson(updated);
  }

  Future<Document> updateTitle({
    required int documentId,
    required String title,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Title cannot be empty.');
    }
    final updated = await _client.updateRow(
      AppConstants.tableRowsEndpoint(AppConstants.documentsTableId),
      documentId,
      {'Title': trimmed},
    );
    return Document.fromJson(updated);
  }

  Future<void> delete({required int documentId}) async {
    await _client.deleteRow(
      AppConstants.tableRowsEndpoint(AppConstants.documentsTableId),
      documentId,
    );
  }
}
