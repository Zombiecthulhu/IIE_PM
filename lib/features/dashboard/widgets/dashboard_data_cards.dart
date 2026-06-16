import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/calendar_event.dart';
import '../../../models/punchlist_item.dart';
import '../../../models/project.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/dashboard_settings_provider.dart';
import '../../../state/navigate_to_project.dart';
import '../../../state/projects_provider.dart';
import '../../../state/active_tab_provider.dart';

class DashboardCardsMenuButton extends ConsumerWidget {
  const DashboardCardsMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(dashboardCardsProvider);
    return PopupMenuButton<DashboardCardId>(
      tooltip: 'Configure dashboard cards',
      onSelected: (_) {},
      itemBuilder: (context) => [
        for (final card in DashboardCardId.values)
          CheckedPopupMenuItem<DashboardCardId>(
            value: card,
            checked: enabled.contains(card),
            child: Text(card.label),
            onTap: () {
              final isOn = enabled.contains(card);
              ref.read(dashboardCardsProvider.notifier).toggle(card, !isOn);
            },
          ),
        const PopupMenuDivider(),
        PopupMenuItem<DashboardCardId>(
          enabled: false,
          child: TextButton.icon(
            onPressed: () =>
                ref.read(dashboardCardsProvider.notifier).resetDefaults(),
            icon: const Icon(Icons.refresh, size: 14),
            label: const Text('Reset defaults'),
          ),
        ),
      ],
      child: const Icon(Icons.tune, size: 17, color: AppColors.navy),
    );
  }
}

class UpcomingScheduleCard extends ConsumerWidget {
  const UpcomingScheduleCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(allCalendarEventsProvider);
    final punchAsync = ref.watch(allPunchlistProvider);
    final projects = ref.watch(projectByIdProvider).valueOrNull ?? const {};

    return _DashboardCard(
      title: 'Upcoming Schedule',
      icon: Icons.calendar_month_outlined,
      child: eventsAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Text(
          'Unable to load events: $e',
          style: const TextStyle(fontSize: 11.5),
        ),
        data: (events) {
          final punch = punchAsync.valueOrNull ?? const <PunchlistItem>[];
          final rows = <_ScheduleRow>[];
          for (final e in events) {
            rows.add(
              _ScheduleRow(
                projectId: e.projectId,
                date: e.date,
                title: e.title,
                tag: e.eventType.isEmpty ? 'Event' : e.eventType,
                isPunchlist: false,
              ),
            );
          }
          for (final p in punch) {
            if (p.dueDate.isEmpty || p.status.toLowerCase() == 'complete') {
              continue;
            }
            rows.add(
              _ScheduleRow(
                projectId: p.projectId,
                date: p.dueDate,
                title: p.title,
                tag: 'Punchlist Due',
                isPunchlist: true,
              ),
            );
          }
          rows.sort((a, b) => a.date.compareTo(b.date));
          final upcoming = rows
              .where((r) {
                final dt = DateTime.tryParse(r.date);
                return dt == null || !dt.isBefore(DateTime.now());
              })
              .take(6)
              .toList();
          if (upcoming.isEmpty) {
            return const _EmptyMini(
              'No upcoming events or due punchlist items.',
            );
          }
          return ListView.separated(
            itemCount: upcoming.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final row = upcoming[i];
              final project = projects[row.projectId];
              return _DashboardListRow(
                date: row.date,
                title: row.title.isEmpty ? '(untitled)' : row.title,
                tag: row.tag,
                tagColor:
                    row.isPunchlist ? Colors.red.shade700 : AppColors.navy,
                onTap: project == null
                    ? null
                    : () => navigateToProjectTab(
                          ref,
                          project,
                          tab: row.isPunchlist
                              ? ProjectTab.punchlist
                              : ProjectTab.schedule,
                        ),
              );
            },
          );
        },
      ),
    );
  }
}

class MonthlyCalendarWidgetCard extends ConsumerStatefulWidget {
  const MonthlyCalendarWidgetCard({super.key});

  @override
  ConsumerState<MonthlyCalendarWidgetCard> createState() =>
      _MonthlyCalendarWidgetCardState();
}

class _MonthlyCalendarWidgetCardState
    extends ConsumerState<MonthlyCalendarWidgetCard> {
  DateTime _focusedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(allCalendarEventsProvider);
    final punchAsync = ref.watch(allPunchlistProvider);
    final projectById =
        ref.watch(projectByIdProvider).valueOrNull ?? const <int, Project>{};
    return _DashboardCard(
      title: 'Monthly Calendar',
      icon: Icons.calendar_view_month,
      child: eventsAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Text(
          'Unable to load month: $e',
          style: const TextStyle(fontSize: 11.5),
        ),
        data: (events) {
          final punch = punchAsync.valueOrNull ?? const <PunchlistItem>[];
          final now = DateTime.now();
          final first = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
          final startOffset = first.weekday % 7;
          final daysInMonth = DateTime(
            _focusedMonth.year,
            _focusedMonth.month + 1,
            0,
          ).day;
          final itemsByDay = <int, List<_DashCalItem>>{};
          for (final e in events) {
            final d = DateTime.tryParse(e.date);
            if (d == null ||
                d.year != _focusedMonth.year ||
                d.month != _focusedMonth.month) {
              continue;
            }
            itemsByDay
                .putIfAbsent(d.day, () => [])
                .add(
                  _DashCalItem.event(
                    day: d.day,
                    event: e,
                    project: projectById[e.projectId],
                  ),
                );
          }
          for (final p in punch) {
            if (p.status.toLowerCase() == 'complete') {
              continue;
            }
            final d = DateTime.tryParse(p.dueDate);
            if (d == null ||
                d.year != _focusedMonth.year ||
                d.month != _focusedMonth.month) {
              continue;
            }
            itemsByDay
                .putIfAbsent(d.day, () => [])
                .add(
                  _DashCalItem.punchlist(
                    day: d.day,
                    item: p,
                    project: projectById[p.projectId],
                  ),
                );
          }
          final cells = <int?>[];
          for (var i = 0; i < startOffset; i++) {
            cells.add(null);
          }
          for (var day = 1; day <= daysInMonth; day++) {
            cells.add(day);
          }
          while (cells.length % 7 != 0) {
            cells.add(null);
          }

          return Column(
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  final narrow = c.maxWidth < AppBreakpoints.phone;
                  final nav = [
                    TextButton(
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month - 1,
                          1,
                        );
                      }),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 26),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: const Text('Prev', style: TextStyle(fontSize: 11)),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(now.year, now.month, 1);
                      }),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 26),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child:
                          const Text('Today', style: TextStyle(fontSize: 11)),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month + 1,
                          1,
                        );
                      }),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 26),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: const Text('Next', style: TextStyle(fontSize: 11)),
                    ),
                  ];
                  if (narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${_monthAbbrevNum(_focusedMonth.month)} ${_focusedMonth.year}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(spacing: 4, children: nav),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Text(
                        '${_monthAbbrevNum(_focusedMonth.month)} ${_focusedMonth.year}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const Spacer(),
                      ...nav,
                    ],
                  );
                },
              ),
              const SizedBox(height: 4),
              const Row(
                children: [
                  _WeekLbl('Sun'),
                  _WeekLbl('Mon'),
                  _WeekLbl('Tue'),
                  _WeekLbl('Wed'),
                  _WeekLbl('Thu'),
                  _WeekLbl('Fri'),
                  _WeekLbl('Sat'),
                ],
              ),
              const SizedBox(height: 4),
              for (var r = 0; r < cells.length / 7; r++)
                Row(
                  children: [
                    for (var c = 0; c < 7; c++)
                      _DashboardMonthCell(
                        day: cells[r * 7 + c],
                        items: cells[r * 7 + c] == null
                            ? const <_DashCalItem>[]
                            : (itemsByDay[cells[r * 7 + c]!] ??
                                  const <_DashCalItem>[]),
                        isToday:
                            cells[r * 7 + c] == now.day &&
                            _focusedMonth.month == now.month &&
                            _focusedMonth.year == now.year,
                        onOpenItem: (item) {
                          final project = item.project;
                          if (project == null) return;
                          navigateToProjectTab(
                            ref,
                            project,
                            tab: item.isPunchlist
                                ? ProjectTab.punchlist
                                : ProjectTab.schedule,
                          );
                        },
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class PunchlistSummaryCard extends ConsumerWidget {
  const PunchlistSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allPunchlistProvider);
    return _DashboardCard(
      title: 'Punchlist Snapshot',
      icon: Icons.playlist_add_check_circle_outlined,
      child: async.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Text(
          'Unable to load punchlist: $e',
          style: const TextStyle(fontSize: 11.5),
        ),
        data: (rows) {
          final open = rows
              .where((r) => r.status.toLowerCase() == 'open')
              .length;
          final inProgress = rows
              .where((r) => r.status.toLowerCase() == 'in progress')
              .length;
          final complete = rows
              .where((r) => r.status.toLowerCase() == 'complete')
              .length;
          final today = DateTime.now();
          final overdue = rows.where((r) {
            if (r.status.toLowerCase() == 'complete') return false;
            final dt = DateTime.tryParse(r.dueDate);
            return dt != null && dt.isBefore(today);
          }).length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatRow(label: 'Open', value: '$open'),
              _StatRow(label: 'In Progress', value: '$inProgress'),
              _StatRow(label: 'Overdue', value: '$overdue'),
              const Divider(height: 12),
              _StatRow(label: 'Complete', value: '$complete'),
            ],
          );
        },
      ),
    );
  }
}

class ActiveProjectsCard extends ConsumerWidget {
  const ActiveProjectsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(projectsProvider);
    return _DashboardCard(
      title: 'Projects',
      icon: Icons.work_outline,
      child: async.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Text(
          'Unable to load projects: $e',
          style: const TextStyle(fontSize: 11.5),
        ),
        data: (projects) {
          final active = projects
              .where((p) => p.status.toLowerCase() == 'active')
              .length;
          final hold = projects
              .where((p) => p.status.toLowerCase().contains('hold'))
              .length;
          final completed = projects
              .where((p) => p.status.toLowerCase() == 'completed')
              .length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatRow(label: 'Total', value: '${projects.length}'),
              _StatRow(label: 'Active', value: '$active'),
              _StatRow(label: 'On Hold', value: '$hold'),
              _StatRow(label: 'Completed', value: '$completed'),
            ],
          );
        },
      ),
    );
  }
}

class RecentReportsCard extends ConsumerWidget {
  const RecentReportsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(allDailyReportsProvider);
    final projects = ref.watch(projectByIdProvider).valueOrNull ?? const {};
    return _DashboardCard(
      title: 'Recent Reports',
      icon: Icons.assessment_outlined,
      child: reportsAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Text(
          'Unable to load reports: $e',
          style: const TextStyle(fontSize: 11.5),
        ),
        data: (rows) {
          final recent = [...rows]..sort((a, b) => b.date.compareTo(a.date));
          final top = recent.take(5).toList();
          if (top.isEmpty) return const _EmptyMini('No daily reports yet.');
          return ListView.separated(
            itemCount: top.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final row = top[i];
              final p = projects[row.projectId];
              return _DashboardListRow(
                date: row.date,
                title: row.workPerformed.isEmpty
                    ? '(no work summary)'
                    : row.workPerformed,
                tag: p?.projectNumber ?? '',
                tagColor: AppColors.navy,
                onTap: null,
              );
            },
          );
        },
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    required this.icon,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _DashboardListRow extends StatelessWidget {
  const _DashboardListRow({
    required this.date,
    required this.title,
    required this.tag,
    required this.tagColor,
    this.onTap,
  });

  final String date;
  final String title;
  final String tag;
  final Color tagColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < AppBreakpoints.phone;
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (tag.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _Tag(text: tag, color: tagColor),
                ],
              ],
            )
          : Row(
              children: [
                SizedBox(
                  width: 86,
                  child: Text(
                    date,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (tag.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: _Tag(text: tag, color: tagColor),
                  ),
                ],
              ],
            ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _EmptyMini extends StatelessWidget {
  const _EmptyMini(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
      ),
    );
  }
}

class _ScheduleRow {
  const _ScheduleRow({
    required this.projectId,
    required this.date,
    required this.title,
    required this.tag,
    required this.isPunchlist,
  });
  final int projectId;
  final String date;
  final String title;
  final String tag;
  final bool isPunchlist;
}

class _WeekLbl extends StatelessWidget {
  const _WeekLbl(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DashboardMonthCell extends StatelessWidget {
  const _DashboardMonthCell({
    required this.day,
    required this.items,
    required this.isToday,
    required this.onOpenItem,
  });
  final int? day;
  final List<_DashCalItem> items;
  final bool isToday;
  final ValueChanged<_DashCalItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: day == null || items.isEmpty
            ? ''
            : items
                  .take(8)
                  .map((e) => '• ${e.title.isEmpty ? '(untitled)' : e.title}')
                  .join('\n'),
        child: InkWell(
          onTap: day == null || items.isEmpty
              ? null
              : () => onOpenItem(items.first),
          child: Container(
            height: 36,
            margin: const EdgeInsets.all(1),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: BoxDecoration(
              color: isToday
                  ? AppColors.navy.withValues(alpha: 0.1)
                  : AppColors.surface,
              border: Border.all(
                color: isToday
                    ? AppColors.navy.withValues(alpha: 0.5)
                    : AppColors.border,
              ),
              borderRadius: BorderRadius.circular(3),
            ),
            child: day == null
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: isToday
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      if (items.isNotEmpty)
                        Wrap(
                          spacing: 2,
                          children: [
                            for (final color in _dotColors(items).take(3))
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  List<Color> _dotColors(List<_DashCalItem> items) {
    final out = <Color>[];
    for (final item in items) {
      final c = item.isPunchlist ? Colors.red.shade700 : AppColors.navy;
      if (!out.any((e) => e.toARGB32() == c.toARGB32())) {
        out.add(c);
      }
    }
    return out;
  }
}

class _DashCalItem {
  const _DashCalItem({
    required this.day,
    required this.title,
    required this.isPunchlist,
    required this.project,
  });

  factory _DashCalItem.event({
    required int day,
    required CalendarEvent event,
    required Project? project,
  }) => _DashCalItem(
    day: day,
    title: event.title,
    isPunchlist: false,
    project: project,
  );

  factory _DashCalItem.punchlist({
    required int day,
    required PunchlistItem item,
    required Project? project,
  }) => _DashCalItem(
    day: day,
    title: item.title,
    isPunchlist: true,
    project: project,
  );

  final int day;
  final String title;
  final bool isPunchlist;
  final Project? project;
}

String _monthAbbrevNum(int month) {
  const months = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return month >= 1 && month <= 12 ? months[month] : 'Unknown';
}
