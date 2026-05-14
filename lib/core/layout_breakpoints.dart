import 'package:flutter/material.dart';

/// Shared layout breakpoints for shell, dashboard, and dialogs.
abstract final class AppBreakpoints {
  /// [GlobalNavBar] switches to compact user chip / hides clock.
  static const double navCompact = 900;

  /// Project workspace uses a [Drawer] instead of a persistent sidebar.
  static const double projectDrawer = 720;

  static const double dashboardTwoCol = 720;
  static const double dashboardThreeCol = 1100;

  static bool showProjectDrawer(double width) => width < projectDrawer;

  static bool navIsCompact(double width) => width < navCompact;

  /// Horizontal padding for scrollable pages (tighter on very small phones).
  static double pageHorizontalPadding(double width) =>
      width < 400 ? 12.0 : 16.0;

  /// Safe insets for full-screen dialogs on phones vs desktop.
  static EdgeInsets dialogInsets(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = MediaQuery.paddingOf(context);
    final h = w < 520 ? 10.0 : (w < 900 ? 20.0 : 40.0);
    return EdgeInsets.fromLTRB(
      pad.left + h,
      pad.top + 16,
      pad.right + h,
      pad.bottom + 16,
    );
  }
}
