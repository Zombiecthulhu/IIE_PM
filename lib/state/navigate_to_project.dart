import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/project.dart';
import 'auth_session_notifier.dart';
import 'active_module_provider.dart';
import 'active_project_provider.dart';
import 'active_tab_provider.dart';
import 'project_tab_permissions.dart';

/// Activates [project] in the project workspace at the given [tab] and clears
/// any active cross-project module page. Used by drill-throughs from Module
/// pages (Time Cards, Calendar, Files & Photos, …) into the per-project view.
void navigateToProjectTab(
  WidgetRef ref,
  Project project, {
  required ProjectTab tab,
}) {
  ref.read(activeModuleProvider.notifier).state = null;
  ref.read(activeProjectProvider.notifier).state = project;
  final auth = ref.read(authNotifierProvider);
  ref.read(activeTabProvider.notifier).state = effectiveProjectTab(tab, auth);
}
