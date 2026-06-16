import 'package:flutter/material.dart';

/// Shared layout breakpoints for shell, dashboard, and dialogs.
abstract final class AppBreakpoints {
  /// Phone-sized layouts (single column shell tweaks).
  static const double phone = 600;

  /// Project workspace uses a [Drawer] instead of a persistent sidebar.
  static const double projectDrawer = 720;

  /// Folder tree uses bottom sheet instead of left rail.
  static const double folderPanel = 720;

  /// [GlobalNavBar] switches to compact user chip / compact clock.
  static const double navCompact = 900;

  static const double dashboardTwoCol = 720;
  static const double dashboardThreeCol = 1100;

  static bool isPhone(double width) => width < phone;

  static bool isTablet(double width) => width >= phone && width < navCompact;

  static bool useCompactShell(double width) => width < navCompact;

  static bool showProjectDrawer(double width) => width < projectDrawer;

  static bool useFolderPanelRail(double width) => width >= folderPanel;

  static bool navIsCompact(double width) => width < navCompact;

  static double pageHorizontalPadding(double width) =>
      width < 400 ? 12.0 : 16.0;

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

  static double dialogMaxWidth(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return (w - 32).clamp(280.0, 600.0);
  }
}
