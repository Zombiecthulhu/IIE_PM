import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import 'auth_session_notifier.dart';

/// Office Admin + Project Manager may create, edit, and change CO status.
bool canManageChangeOrders(String role) =>
    AppConstants.isChangeOrderManagerRole(role);

/// Approving / voting on a change order is restricted to the manager roles.
bool canApproveChangeOrders(String role) =>
    AppConstants.isChangeOrderManagerRole(role);

final canManageChangeOrdersProvider = Provider<bool>(
  (ref) => canManageChangeOrders(ref.watch(authNotifierProvider).employeeRole),
);

final canApproveChangeOrdersProvider = Provider<bool>(
  (ref) => canApproveChangeOrders(ref.watch(authNotifierProvider).employeeRole),
);
