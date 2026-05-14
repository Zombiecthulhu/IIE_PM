import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/projects_repository.dart';
import '../models/project.dart';

/// Live list of projects from the Baserow Projects table, pre-sorted by job
/// number (natural ordering). Consumers can re-sort if they need a different
/// view (e.g. the Select Project dialog), but ascending job # is the default.
final projectsProvider = FutureProvider<List<Project>>((ref) async {
  final repo = ref.watch(projectsRepositoryProvider);
  final all = await repo.fetchProjects();
  final sorted = [...all]..sort(Project.compareByJobNumberThenName);
  return sorted;
});
