import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/calendar_repository.dart';
import '../../../models/calendar_event.dart';
import '../../../models/project.dart';
import '../../../models/punchlist_item.dart';
import '../../../state/active_tab_provider.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/calendar_event_form_dialog.dart';
import '../widgets/data_card.dart';
import '../widgets/empty_state.dart';

class ScheduleTab extends ConsumerStatefulWidget {
  const ScheduleTab({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends ConsumerState<ScheduleTab> {
  bool _includePunchlistDue = true;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(calendarByProjectProvider(widget.project.id));
    final punchlistAsync = ref.watch(
      punchlistByProjectProvider(widget.project.id),
    );
    final allProjects =
        ref.watch(projectByIdProvider).valueOrNull?.values.toList() ??
        const <Project>[];

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () =>
            ref.invalidate(calendarByProjectProvider(widget.project.id)),
      ),
      data: (events) {
        final upcoming = <CalendarEvent>[];
        final past = <CalendarEvent>[];
        final today = DateTime.now();
        for (final e in events) {
          final dt = DateTime.tryParse(e.date);
          if (dt == null || !dt.isBefore(today)) {
            upcoming.add(e);
          } else {
            past.add(e);
          }
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_month_outlined,
                            size: 16,
                            color: AppColors.navy,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Schedule',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      FilterChip(
                        label: const Text(
                          'Show Punchlist Due',
                          style: TextStyle(fontSize: 11),
                        ),
                        selected: _includePunchlistDue,
                        onSelected: (v) =>
                            setState(() => _includePunchlistDue = v),
                        visualDensity: VisualDensity.compact,
                      ),
                      FilledButton.icon(
                        onPressed: () => _createEvent(context, allProjects),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('New Event'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (events.isEmpty)
                const EmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: 'No scheduled events for this project',
                  subtitle:
                      'Meetings, inspections, deadlines and reminders added in Baserow will list here.',
                ),
              if (upcoming.isNotEmpty) ...[
                _EventsCard(
                  title: 'Upcoming',
                  icon: Icons.event_outlined,
                  events: upcoming,
                  onEdit: _editEvent,
                  onDelete: _deleteEvent,
                ),
                const SizedBox(height: 12),
              ],
              if (past.isNotEmpty)
                _EventsCard(
                  title: 'Past',
                  icon: Icons.history,
                  events: past.reversed.toList(),
                  onEdit: _editEvent,
                  onDelete: _deleteEvent,
                ),
              if (_includePunchlistDue) ...[
                const SizedBox(height: 12),
                _PunchlistDueCard(
                  async: punchlistAsync,
                  onOpenPunchlist: () =>
                      ref.read(activeTabProvider.notifier).state =
                          ProjectTab.punchlist,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _createEvent(
    BuildContext context,
    List<Project> allProjects,
  ) async {
    final auth = ref.read(authNotifierProvider);
    final input = await CalendarEventFormDialog.show(
      context,
      projects: allProjects,
      fixedProjectId: widget.project.id,
      defaultCreatedById: auth.employeeId,
    );
    if (input == null) return;
    await ref.read(calendarRepositoryProvider).create(input);
    ref.invalidate(calendarByProjectProvider(widget.project.id));
    ref.invalidate(allCalendarEventsProvider);
  }

  Future<void> _editEvent(CalendarEvent event) async {
    final auth = ref.read(authNotifierProvider);
    final allProjects =
        ref.read(projectByIdProvider).valueOrNull?.values.toList() ??
        const <Project>[];
    final input = await CalendarEventFormDialog.show(
      context,
      projects: allProjects,
      fixedProjectId: widget.project.id,
      initial: event,
      defaultCreatedById: auth.employeeId,
    );
    if (input == null) return;
    await ref.read(calendarRepositoryProvider).update(event.id, input);
    ref.invalidate(calendarByProjectProvider(widget.project.id));
    ref.invalidate(allCalendarEventsProvider);
  }

  Future<void> _deleteEvent(CalendarEvent event) async {
    await ref.read(calendarRepositoryProvider).delete(event.id);
    ref.invalidate(calendarByProjectProvider(widget.project.id));
    ref.invalidate(allCalendarEventsProvider);
  }
}

class _EventsCard extends StatelessWidget {
  const _EventsCard({
    required this.title,
    required this.icon,
    required this.events,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final IconData icon;
  final List<CalendarEvent> events;
  final ValueChanged<CalendarEvent> onEdit;
  final ValueChanged<CalendarEvent> onDelete;

  @override
  Widget build(BuildContext context) {
    return DataCard(
      title: title,
      icon: icon,
      trailing: Text(
        '${events.length}',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < events.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _EventRow(event: events[i], onEdit: onEdit, onDelete: onDelete),
          ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.onEdit,
    required this.onDelete,
  });
  final CalendarEvent event;
  final ValueChanged<CalendarEvent> onEdit;
  final ValueChanged<CalendarEvent> onDelete;

  @override
  Widget build(BuildContext context) {
    final color = _typeColor(event.eventType);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                Text(
                  _monthAbbrev(event.date),
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  _day(event.date),
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.title.isEmpty ? '(untitled)' : event.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (event.eventType.isNotEmpty)
                      TagChip(text: event.eventType, color: color),
                  ],
                ),
                if (event.time.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.schedule,
                          size: 11,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          event.time,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (event.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      event.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, height: 1.35),
                    ),
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                onEdit(event);
              } else if (value == 'delete') {
                onDelete(event);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }

  static Color _typeColor(String t) {
    switch (t.toLowerCase()) {
      case 'meeting':
        return AppColors.navy;
      case 'reminder':
        return AppColors.statusPending;
      case 'deadline':
        return Colors.red.shade700;
      case 'inspection':
        return AppColors.statusComplete;
      default:
        return AppColors.textSecondary;
    }
  }

  static String _monthAbbrev(String iso) {
    if (iso.length < 10) return '—';
    final m = int.tryParse(iso.substring(5, 7)) ?? 0;
    const months = [
      '',
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return m >= 1 && m <= 12 ? months[m] : '—';
  }

  static String _day(String iso) {
    if (iso.length < 10) return '—';
    return int.tryParse(iso.substring(8, 10))?.toString() ?? '—';
  }
}

class _PunchlistDueCard extends StatelessWidget {
  const _PunchlistDueCard({required this.async, required this.onOpenPunchlist});
  final AsyncValue<List<PunchlistItem>> async;
  final VoidCallback onOpenPunchlist;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => ErrorCard(error: e),
      data: (items) {
        final due =
            items
                .where(
                  (i) =>
                      i.dueDate.isNotEmpty &&
                      i.status.toLowerCase() != 'complete',
                )
                .toList()
              ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
        if (due.isEmpty) {
          return const EmptyState(
            icon: Icons.playlist_add_check_circle_outlined,
            title: 'No open punchlist items with due dates',
          );
        }
        return DataCard(
          title: 'Punchlist Due',
          icon: Icons.playlist_add_check_circle_outlined,
          trailing: Text(
            '${due.length}',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < due.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                InkWell(
                  onTap: onOpenPunchlist,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                due[i].title.isEmpty
                                    ? '(untitled)'
                                    : due[i].title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${due[i].location.isEmpty ? 'No location' : due[i].location}  •  ${due[i].assignedTo.isEmpty ? 'Unassigned' : due[i].assignedTo}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TagChip(
                          text: due[i].priority.isEmpty
                              ? 'Priority'
                              : due[i].priority,
                          color: due[i].priority.toLowerCase() == 'high'
                              ? Colors.red.shade700
                              : (due[i].priority.toLowerCase() == 'medium'
                                    ? AppColors.statusPending
                                    : AppColors.statusInactive),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          due[i].dueDate,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
