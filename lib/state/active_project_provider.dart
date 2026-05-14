import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/project.dart';

/// The project currently being viewed in the workspace.
///
/// `null` means show the Dashboard. Setting it to a [Project] pushes the
/// AppShell body into the Project Page (the top bars stay mounted).
final activeProjectProvider = StateProvider<Project?>((ref) => null);
