import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/punchlist_item.dart';
import 'baserow_client.dart';

final punchlistRepositoryProvider = Provider<PunchlistRepository>(
  (ref) => PunchlistRepository(ref.watch(baserowClientProvider)),
);

class PunchlistInput {
  const PunchlistInput({
    required this.title,
    required this.projectId,
    this.status = '',
    this.priority = '',
    this.assignedToId,
    this.location = '',
    this.description = '',
    this.dueDate = '',
    this.completedDate = '',
    this.createdById,
    this.beforePhotos = const [],
    this.afterPhotos = const [],
  });

  final String title;
  final int projectId;
  final String status;
  final String priority;
  final int? assignedToId;
  final String location;
  final String description;
  final String dueDate;
  final String completedDate;
  final int? createdById;
  final List<UploadedFile> beforePhotos;
  final List<UploadedFile> afterPhotos;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Title': title,
      'Project': [projectId],
      if (status.isNotEmpty) 'Status': status,
      if (priority.isNotEmpty) 'Priority': priority,
      if (assignedToId != null) 'Assigned To': [assignedToId],
      if (location.isNotEmpty) 'Location': location,
      if (description.isNotEmpty) 'Description': description,
      if (dueDate.isNotEmpty) 'Due Date': dueDate,
      if (completedDate.isNotEmpty) 'Completed Date': completedDate,
      if (createdById != null) 'Created By': [createdById],
      if (beforePhotos.isNotEmpty)
        'Before Photo': beforePhotos.map((f) => f.toFileFieldEntry()).toList(),
      if (afterPhotos.isNotEmpty)
        'After Photo': afterPhotos.map((f) => f.toFileFieldEntry()).toList(),
    };
  }
}

class PunchlistRepository {
  PunchlistRepository(this._client);
  final BaserowClient _client;

  Future<List<PunchlistItem>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.punchlistTableId),
      query: {
        'filter__Project__link_row_has': '$projectId',
        'order_by': '-Due Date',
      },
    );
    return rows.map(PunchlistItem.fromJson).toList();
  }

  Future<List<PunchlistItem>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.punchlistTableId),
      query: {'order_by': '-Due Date'},
    );
    return rows.map(PunchlistItem.fromJson).toList();
  }

  Future<PunchlistItem> create(PunchlistInput input) async {
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.punchlistTableId),
      input.toBaserowBody(),
    );
    return PunchlistItem.fromJson(created);
  }

  Future<PunchlistItem> update(int rowId, PunchlistInput input) async {
    final updated = await _client.updateRow(
      AppConstants.tableRowsEndpoint(AppConstants.punchlistTableId),
      rowId,
      input.toBaserowBody(),
    );
    return PunchlistItem.fromJson(updated);
  }

  Future<void> delete(int rowId) {
    return _client.deleteRow(
      AppConstants.tableRowsEndpoint(AppConstants.punchlistTableId),
      rowId,
    );
  }
}
