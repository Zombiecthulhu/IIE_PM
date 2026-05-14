import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/project.dart';
import 'baserow_client.dart';

final projectsRepositoryProvider = Provider<ProjectsRepository>((ref) {
  return ProjectsRepository(ref.watch(baserowClientProvider));
});

/// Read-only repo for the Projects table. CRUD comes later.
class ProjectsRepository {
  ProjectsRepository(this._client);

  final BaserowClient _client;

  Future<List<Project>> fetchProjects() async {
    final rows = await _client.getRows(AppConstants.projectsEndpoint);
    return rows.map(Project.fromJson).toList();
  }
}
