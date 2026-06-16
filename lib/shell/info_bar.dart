import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/layout_breakpoints.dart';
import '../core/theme/app_theme.dart';
import '../features/project/project_workspace_scaffold_key.dart';
import '../state/active_module_provider.dart';
import '../state/active_project_provider.dart';
import '../state/active_tab_provider.dart';
import '../state/auth_session_notifier.dart';
import '../state/auth_state.dart';
import '../state/baserow_reachability_notifier.dart';
import '../state/module_permissions.dart';

/// Sub-header that sits directly under the GlobalNavBar.
///
/// Left: home / drawer + page title. Center: company name. Right: status + settings.
class InfoBar extends ConsumerWidget {
  const InfoBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeProjectProvider);
    final tab = ref.watch(activeTabProvider);
    final module = ref.watch(activeModuleProvider);

    final allowed = ref.watch(allowedModulesProvider);
    final scheme = Theme.of(context).colorScheme;
    final divider = Theme.of(context).dividerColor;

    final titleWidget = module != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(module.icon, size: 14, color: scheme.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  module.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: scheme.primary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          )
        : active == null
            ? Text(
                'Dashboard',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: scheme.onSurface,
                ),
              )
            : Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: active.projectNumber,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: scheme.primary,
                        letterSpacing: 0.3,
                      ),
                    ),
                    TextSpan(
                      text: '   ·   ',
                      style: TextStyle(
                        color: scheme.onSurface.withValues(alpha: 0.55),
                        fontSize: 13,
                      ),
                    ),
                    TextSpan(
                      text: tab.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
                overflow: TextOverflow.ellipsis,
              );

    final w = MediaQuery.sizeOf(context).width;
    final phone = AppBreakpoints.isPhone(w);
    final sidePad = phone ? 0.0 : (w * 0.14).clamp(56.0, 120.0);
    const rightStrip = 88.0;

    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          bottom: BorderSide(color: divider),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Home / Dashboard',
                icon: Icon(Icons.home_outlined,
                    size: 18, color: scheme.primary),
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: () {
                  ref.read(activeModuleProvider.notifier).state = null;
                  ref.read(activeProjectProvider.notifier).state = null;
                  ref.read(activeTabProvider.notifier).state =
                      ProjectTab.summary;
                },
              ),
              if (active != null &&
                  module == null &&
                  AppBreakpoints.showProjectDrawer(
                      MediaQuery.sizeOf(context).width))
                IconButton(
                  tooltip: 'Project menu',
                  icon: Icon(Icons.menu, size: 18, color: scheme.primary),
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: () =>
                      projectWorkspaceScaffoldKey.currentState?.openDrawer(),
                ),
              const SizedBox(width: 4),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: titleWidget,
                ),
              ),
              const SizedBox(width: rightStrip),
            ],
          ),
          if (!phone)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sidePad),
              child: Text(
                AppConstants.companyName,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: scheme.primary,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _BaserowConnectivityDot(),
                IconButton(
                  tooltip: 'Settings',
                  icon: Icon(Icons.settings_outlined,
                      size: 18,
                      color: scheme.onSurface.withValues(alpha: 0.65)),
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: () {
                    if (!allowed.contains(AppModule.settings)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Settings are not available for this account.',
                          ),
                        ),
                      );
                      return;
                    }
                    ref.read(activeModuleProvider.notifier).state =
                        AppModule.settings;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BaserowConnectivityDot extends ConsumerWidget {
  const _BaserowConnectivityDot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    if (auth.kind == AuthKind.testBypass) {
      return const SizedBox.shrink();
    }
    final reach = ref.watch(baserowReachabilityProvider);
    late final Color c;
    late final String tip;
    switch (reach.phase) {
      case ReachPhase.unknown:
      case ReachPhase.checking:
        c = AppColors.textSecondary;
        tip = 'Checking Baserow…';
      case ReachPhase.online:
        c = AppColors.statusActive;
        tip = 'Baserow reachable';
      case ReachPhase.offline:
        c = Colors.red.shade700;
        tip = reach.detail ??
            'Cannot reach Baserow — check network or Cloudflare access';
    }
    return InkWell(
      onTap: () =>
          ref.read(baserowReachabilityProvider.notifier).checkNow(),
      borderRadius: BorderRadius.circular(12),
      child: Tooltip(
        message: tip,
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
        ),
      ),
    );
  }
}