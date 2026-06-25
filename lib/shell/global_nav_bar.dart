import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/layout_breakpoints.dart';
import '../core/theme/app_theme.dart';
import '../state/active_module_provider.dart';
import '../state/active_project_provider.dart';
import '../state/app_theme_settings_provider.dart';
import '../state/auth_session_notifier.dart';
import '../state/auth_state.dart';
import '../state/module_permissions.dart';
import 'live_clock.dart';
import 'select_project_dialog.dart';

/// Top global nav bar that stays mounted for the lifetime of the app.
///
/// Layout: left cluster (logo, project, menu), centered user, date/time on the right.
class GlobalNavBar extends ConsumerWidget {
  const GlobalNavBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeProjectProvider);
    ref.watch(allowedModulesProvider);
    final palette = ref.watch(appThemeSettingsProvider).palette;

    return LayoutBuilder(
      builder: (context, c) {
        final compact = AppBreakpoints.navIsCompact(c.maxWidth);
        final phone = AppBreakpoints.isPhone(c.maxWidth);
        final navBg = AppTheme.navBarBackground(palette);
        final navBorder = AppTheme.navBarBorder(palette);
        return Container(
          height: 56,
          decoration: BoxDecoration(
            color: navBg,
            border: Border(
              bottom: BorderSide(color: navBorder, width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                flex: 5,
                fit: FlexFit.tight,
                child: Row(
                  children: [
                    _LogoBlock(hideLabel: phone),
                    SizedBox(width: phone ? 6 : 12),
                    Expanded(
                      child: _SelectProjectButton(
                        jobNumber: active?.projectNumber,
                        projectName: active?.name,
                        compact: phone,
                        onTap: () => SelectProjectDialog.show(context),
                      ),
                    ),
                    SizedBox(width: phone ? 4 : 8),
                    _MenuButton(compact: phone || compact),
                  ],
                ),
              ),
              Expanded(
                flex: phone ? 2 : 3,
                child: Center(
                  child: _UserChip(compact: compact),
                ),
              ),
              SizedBox(
                width: compact ? 108 : 132,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: LiveClock(compact: compact),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LogoBlock extends StatelessWidget {
  const _LogoBlock({this.hideLabel = false});
  final bool hideLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.bolt, color: Colors.white, size: 20),
        ),
        if (!hideLabel) ...[
          const SizedBox(width: 8),
          const Text(
            'IIE',
            style: TextStyle(
              color: AppColors.textOnNavy,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectProjectButton extends StatelessWidget {
  const _SelectProjectButton({
    required this.jobNumber,
    required this.projectName,
    required this.onTap,
    this.compact = false,
  });

  final String? jobNumber;
  final String? projectName;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final hasProject = jobNumber != null && jobNumber!.isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final iconOnly = w < 40;
        final tight = compact || w < 120;

        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: iconOnly ? 6 : (tight ? 8 : 12),
              vertical: 6,
            ),
            constraints: const BoxConstraints(minHeight: 36),
            decoration: BoxDecoration(
              color: AppColors.navyLight.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(6),
              border:
                  Border.all(color: AppColors.navyLight.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.folder_special_outlined,
                  color: AppColors.textOnNavy,
                  size: 16,
                ),
                if (!iconOnly) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: tight
                        ? Text(
                            hasProject ? jobNumber! : 'Project',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textOnNavy,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          )
                        : hasProject
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    jobNumber!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textOnNavy,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      height: 1.05,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  Text(
                                    projectName ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.78),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 11,
                                      height: 1.1,
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Select Project',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textOnNavy,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                  ),
                  if (!tight) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.expand_more,
                      color: AppColors.textOnNavy,
                      size: 18,
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MenuButton extends ConsumerWidget {
  const _MenuButton({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(allowedModulesProvider);

    PopupMenuItem<AppModule> mi(AppModule m, IconData ic, String label) {
      return PopupMenuItem(
        value: m,
        enabled: allowed.contains(m),
        child: _MenuRow(ic, label),
      );
    }

    return PopupMenuButton<AppModule>(
      tooltip: 'Menu',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 8),
      onSelected: (m) {
        if (allowed.contains(m)) {
          ref.read(activeModuleProvider.notifier).state = m;
        }
      },
      itemBuilder: (_) => [
        mi(AppModule.allProjects, Icons.work_outline, 'All Projects'),
        mi(
          AppModule.directory,
          Icons.perm_contact_calendar_outlined,
          'Directory',
        ),
        mi(
          AppModule.punchlist,
          Icons.playlist_add_check_circle_outlined,
          'Punchlist',
        ),
        mi(
          AppModule.changeOrders,
          Icons.published_with_changes_outlined,
          'Change Order Log',
        ),
        mi(AppModule.timekeeping, Icons.fact_check_outlined, 'Timekeeping'),
        mi(AppModule.dailyLogs, Icons.event_note_outlined, 'Daily Logs'),
        mi(AppModule.calendar, Icons.calendar_month_outlined, 'Calendar'),
        mi(
          AppModule.filesPhotos,
          Icons.photo_library_outlined,
          'Files & Photos',
        ),
        const PopupMenuDivider(),
        mi(AppModule.users, Icons.group_outlined, 'Users'),
        mi(AppModule.fleet, Icons.local_shipping_outlined, 'Fleet'),
        mi(AppModule.settings, Icons.settings_outlined, 'Settings'),
      ],
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: 8,
        ),
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.navyLight.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.menu, color: AppColors.textOnNavy, size: 16),
            if (!compact) ...[
              const SizedBox(width: 6),
              const Text(
                'Menu',
                style: TextStyle(
                  color: AppColors.textOnNavy,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more, color: AppColors.textOnNavy, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.navy),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

String _userInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final p = parts.first;
    return p.length >= 2 ? p.substring(0, 2).toUpperCase() : p[0].toUpperCase();
  }
  return (parts.first[0] + parts[parts.length - 1][0]).toUpperCase();
}

class _UserChip extends ConsumerWidget {
  const _UserChip({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final name = auth.shellDisplayName;
    final role = auth.shellRoleSubtitle;

    final avatar = Container(
      width: 28,
      height: 28,
      decoration: const BoxDecoration(
        color: AppColors.accent,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        _userInitials(name),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        avatar,
        if (!compact) ...[
          const SizedBox(width: 8),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: AppColors.textOnNavy,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  height: 1.1,
                ),
              ),
              if (role.isNotEmpty)
                Text(
                  role,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10.5,
                    height: 1.1,
                  ),
                ),
            ],
          ),
        ],
      ],
    );

    if (auth.kind != AuthKind.jwt && auth.kind != AuthKind.authUsersTable) {
      return label;
    }

    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 40),
      child: label,
      itemBuilder: (_) => const [
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout, size: 18),
              SizedBox(width: 8),
              Text('Sign out'),
            ],
          ),
        ),
      ],
      onSelected: (value) async {
        if (value != 'logout') return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Sign out?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Sign out'),
              ),
            ],
          ),
        );
        if (ok == true && context.mounted) {
          await ref.read(authNotifierProvider.notifier).logout();
        }
      },
    );
  }
}
