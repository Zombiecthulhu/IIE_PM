import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_session_notifier.dart';
import 'auth_state.dart';
import 'cross_project_providers.dart';
import 'projects_provider.dart';

/// Reloads REST-backed caches when login identity/session changes materially.
final authInvalidateBridgeProvider = Provider<void>((ref) {
  ref.listen<AuthState>(
    authNotifierProvider,
    (prev, next) {
      if (prev == null) {
        if (next.canUseApp) _invalidateAll(ref);
        return;
      }
      if (prev.jwtAccess == next.jwtAccess &&
          prev.kind == next.kind &&
          prev.email == next.email &&
          prev.employeeId == next.employeeId &&
          prev.employeeRole == next.employeeRole) {
        return;
      }
      _invalidateAll(ref);
    },
  );
  return;
});

void _invalidateAll(Ref ref) {
  ref.invalidate(projectsProvider);
  ref.invalidate(allDailyReportsProvider);
  ref.invalidate(allDocumentsProvider);
  ref.invalidate(allTimeEntriesProvider);
  ref.invalidate(allCalendarEventsProvider);
  ref.invalidate(allEmployeesProvider);
  ref.invalidate(allTrucksProvider);
  ref.invalidate(allEquipmentProvider);
  ref.invalidate(allFuelCardsProvider);
  ref.invalidate(projectByIdProvider);
}

