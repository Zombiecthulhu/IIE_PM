import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/document_folder.dart';
import 'baserow_client.dart';

final documentFoldersRepositoryProvider = Provider<DocumentFoldersRepository>(
  (ref) => DocumentFoldersRepository(ref.watch(baserowClientProvider)),
);

class DocumentFoldersRepository {
  DocumentFoldersRepository(this._client);
  final BaserowClient _client;

  Future<List<DocumentFolder>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.documentFoldersTableId),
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
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.documentFoldersTableId),
      body,
    );
    return DocumentFolder.fromJson(created);
  }
}
