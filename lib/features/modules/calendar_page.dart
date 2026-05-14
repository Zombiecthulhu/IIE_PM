import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/calendar_repository.dart';
import '../../models/calendar_event.dart';
import '../../models/project.dart';
import '../../models/punchlist_item.dart';
import '../../state/active_tab_provider.dart';
import '../../state/auth_session_notifier.dart';
import '../../state/cross_project_providers.dart';
import '../../state/navigate_to_project.dart';
import '../project/widgets/calendar_event_form_dialog.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  bool _includePunchlistDue = true;
  _CalendarViewMode _viewMode = _CalendarViewMode.month;
  DateTime _focusedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  DateTime? _selectedDay;

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(allCalendarEventsProvider);
    final punchlistAsync = ref.watch(allPunchlistProvider);
    final byId =
        ref.watch(projectByIdProvider).valueOrNull ?? const <int, Project>{};

    return eventsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allCalendarEventsProvider),
      ),
      data: (events) {
        final punchlist = punchlistAsync.valueOrNull ?? const <PunchlistItem>[];
        final rows = _buildRows(events, punchlist);
        if (rows.isEmpty) {
          return const EmptyState(
            icon: Icons.calendar_month_outlined,
            title: 'No calendar events yet',
          );
        }

        final upcoming = <_FeedRow>[];
        final past = <_FeedRow>[];
        final today = DateTime.now();
        for (final row in rows) {
          final dt = DateTime.tryParse(row.dateIso);
          if (dt == null || !dt.isBefore(today)) {
            upcoming.add(row);
          } else {
            past.add(row);
          }
        }

        final byMonth = <String, List<_FeedRow>>{};
        for (final row in upcoming) {
          byMonth.putIfAbsent(_monthKey(row.dateIso), () => []).add(row);
        }
        final months = byMonth.keys.toList();
        final rowsByDay = <String, List<_FeedRow>>{};
        for (final row in rows) {
          final dt = DateTime.tryParse(row.dateIso);
          if (dt == null) continue;
          rowsByDay.putIfAbsent(_dayKey(dt), () => []).add(row);
        }
        final selectedRows = _selectedDay == null
            ? const <_FeedRow>[]
            : (rowsByDay[_dayKey(_selectedDay!)] ?? const <_FeedRow>[]);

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
                            'Calendar',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      FilterChip(
                        label: const Text(
                          'Include Punchlist Due',
                          style: TextStyle(fontSize: 11),
                        ),
                        selected: _includePunchlistDue,
                        onSelected: (v) =>
                            setState(() => _includePunchlistDue = v),
                        visualDensity: VisualDensity.compact,
                      ),
                      SegmentedButton<_CalendarViewMode>(
                        segments: const [
                          ButtonSegment(
                            value: _CalendarViewMode.month,
                            icon: Icon(Icons.calendar_view_month, size: 14),
                            label: Text(
                              'Month',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                          ButtonSegment(
                            value: _CalendarViewMode.week,
                            icon: Icon(Icons.view_week_outlined, size: 14),
                            label: Text(
                              'Week',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                          ButtonSegment(
                            value: _CalendarViewMode.day,
                            icon: Icon(Icons.today_outlined, size: 14),
                            label: Text(
                              'Day',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                        selected: {_viewMode},
                        onSelectionChanged: (s) =>
                            setState(() => _viewMode = s.first),
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            _createEvent(context, byId.values.toList()),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('New Event'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_viewMode == _CalendarViewMode.month)
                _MonthGridCard(
                  focusedMonth: _focusedMonth,
                  selectedDay: _selectedDay,
                  rowsByDay: rowsByDay,
                  onPrevMonth: () => setState(
                    () => _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month - 1,
                      1,
                    ),
                  ),
                  onNextMonth: () => setState(
                    () => _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month + 1,
                      1,
                    ),
                  ),
                  onToday: () => setState(() {
                    final now = DateTime.now();
                    _focusedMonth = DateTime(now.year, now.month, 1);
                    _selectedDay = DateTime(now.year, now.month, now.day);
                  }),
                  onSelectDay: (day) => setState(() => _selectedDay = day),
                ),
              if (_viewMode == _CalendarViewMode.week)
                _WeekListCard(
                  selectedDay: _selectedDay ?? DateTime.now(),
                  rowsByDay: rowsByDay,
                  projectById: byId,
                  onPickDay: (d) => setState(() => _selectedDay = d),
                  onOpenProjectSchedule: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.schedule),
                  onOpenProjectPunchlist: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.punchlist),
                  onEditEvent: (event) =>
                      _editEvent(context, byId.values.toList(), event),
                  onDeleteEvent: (event) => _deleteEvent(event.id),
                ),
              if (_viewMode == _CalendarViewMode.day)
                _SelectedDayCard(
                  selectedDay: _selectedDay ?? DateTime.now(),
                  rows: selectedRows,
                  projectById: byId,
                  onOpenProjectSchedule: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.schedule),
                  onOpenProjectPunchlist: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.punchlist),
                  onEditEvent: (event) =>
                      _editEvent(context, byId.values.toList(), event),
                  onDeleteEvent: (event) => _deleteEvent(event.id),
                  onAddEventForDay: () => _createEventForDay(
                    context,
                    byId.values.toList(),
                    _selectedDay ?? DateTime.now(),
                  ),
                ),
              if (_selectedDay != null) ...[
                const SizedBox(height: 12),
                _SelectedDayCard(
                  selectedDay: _selectedDay!,
                  rows: selectedRows,
                  projectById: byId,
                  onOpenProjectSchedule: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.schedule),
                  onOpenProjectPunchlist: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.punchlist),
                  onEditEvent: (event) =>
                      _editEvent(context, byId.values.toList(), event),
                  onDeleteEvent: (event) => _deleteEvent(event.id),
                  onAddEventForDay: () => _createEventForDay(
                    context,
                    byId.values.toList(),
                    _selectedDay!,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              for (final m in months) ...[
                _MonthCard(
                  title: m,
                  rows: byMonth[m]!,
                  projectById: byId,
                  onOpenProjectSchedule: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.schedule),
                  onOpenProjectPunchlist: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.punchlist),
                  onEditEvent: (event) =>
                      _editEvent(context, byId.values.toList(), event),
                  onDeleteEvent: (event) => _deleteEvent(event.id),
                ),
                const SizedBox(height: 12),
              ],
              if (past.isNotEmpty)
                _MonthCard(
                  title: 'Past',
                  rows: past.reversed.toList(),
                  projectById: byId,
                  onOpenProjectSchedule: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.schedule),
                  onOpenProjectPunchlist: (p) =>
                      navigateToProjectTab(ref, p, tab: ProjectTab.punchlist),
                  onEditEvent: (event) =>
                      _editEvent(context, byId.values.toList(), event),
                  onDeleteEvent: (event) => _deleteEvent(event.id),
                ),
            ],
          ),
        );
      },
    );
  }

  List<_FeedRow> _buildRows(
    List<CalendarEvent> events,
    List<PunchlistItem> punchlist,
  ) {
    final out = <_FeedRow>[];
    for (final e in events) {
      out.add(_FeedRow.event(e));
    }
    if (_includePunchlistDue) {
      for (final item in punchlist) {
        if (item.dueDate.isEmpty || item.status.toLowerCase() == 'complete') {
          continue;
        }
        out.add(_FeedRow.punchlist(item));
      }
    }
    out.sort((a, b) => a.dateIso.compareTo(b.dateIso));
    return out;
  }

  Future<void> _createEvent(
    BuildContext context,
    List<Project> projects,
  ) async {
    final auth = ref.read(authNotifierProvider);
    final input = await CalendarEventFormDialog.show(
      context,
      projects: projects,
      defaultCreatedById: auth.employeeId,
    );
    if (input == null) return;
    await ref.read(calendarRepositoryProvider).create(input);
    ref.invalidate(allCalendarEventsProvider);
  }

  Future<void> _createEventForDay(
    BuildContext context,
    List<Project> projects,
    DateTime day,
  ) async {
    final auth = ref.read(authNotifierProvider);
    final presetDate = _dayKey(day);
    final input = await CalendarEventFormDialog.show(
      context,
      projects: projects,
      defaultCreatedById: auth.employeeId,
      presetDate: presetDate,
    );
    if (input == null) return;
    await ref.read(calendarRepositoryProvider).create(input);
    ref.invalidate(allCalendarEventsProvider);
  }

  Future<void> _editEvent(
    BuildContext context,
    List<Project> projects,
    CalendarEvent event,
  ) async {
    final auth = ref.read(authNotifierProvider);
    final input = await CalendarEventFormDialog.show(
      context,
      projects: projects,
      initial: event,
      defaultCreatedById: auth.employeeId,
    );
    if (input == null) return;
    await ref.read(calendarRepositoryProvider).update(event.id, input);
    ref.invalidate(allCalendarEventsProvider);
  }

  Future<void> _deleteEvent(int eventId) async {
    await ref.read(calendarRepositoryProvider).delete(eventId);
    ref.invalidate(allCalendarEventsProvider);
  }
}

class _MonthGridCard extends StatelessWidget {
  const _MonthGridCard({
    required this.focusedMonth,
    required this.selectedDay,
    required this.rowsByDay,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onToday,
    required this.onSelectDay,
  });

  final DateTime focusedMonth;
  final DateTime? selectedDay;
  final Map<String, List<_FeedRow>> rowsByDay;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final startOffset = first.weekday % 7;
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final cells = <DateTime?>[];
    for (var i = 0; i < startOffset; i++) {
      cells.add(null);
    }
    for (var day = 1; day <= daysInMonth; day++) {
      cells.add(DateTime(focusedMonth.year, focusedMonth.month, day));
    }
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.calendar_view_month,
                  size: 16,
                  color: AppColors.navy,
                ),
                const SizedBox(width: 8),
                Text(
                  '${_monthName(focusedMonth.month)} ${focusedMonth.year}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                TextButton(onPressed: onToday, child: const Text('Today')),
                OutlinedButton.icon(
                  onPressed: onPrevMonth,
                  icon: const Icon(Icons.chevron_left, size: 14),
                  label: const Text('Previous'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: onNextMonth,
                  icon: const Icon(Icons.chevron_right, size: 14),
                  label: const Text('Next'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: const [
                _Weekday('Sun'),
                _Weekday('Mon'),
                _Weekday('Tue'),
                _Weekday('Wed'),
                _Weekday('Thu'),
                _Weekday('Fri'),
                _Weekday('Sat'),
              ],
            ),
            const SizedBox(height: 4),
            for (var row = 0; row < cells.length / 7; row++)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var col = 0; col < 7; col++)
                    _DayCell(
                      day: cells[row * 7 + col],
                      selectedDay: selectedDay,
                      rowsByDay: rowsByDay,
                      onSelectDay: onSelectDay,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectedDayCard extends StatelessWidget {
  const _SelectedDayCard({
    required this.selectedDay,
    required this.rows,
    required this.projectById,
    required this.onOpenProjectSchedule,
    required this.onOpenProjectPunchlist,
    required this.onEditEvent,
    required this.onDeleteEvent,
    required this.onAddEventForDay,
  });

  final DateTime selectedDay;
  final List<_FeedRow> rows;
  final Map<int, Project> projectById;
  final ValueChanged<Project> onOpenProjectSchedule;
  final ValueChanged<Project> onOpenProjectPunchlist;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<CalendarEvent> onDeleteEvent;
  final VoidCallback onAddEventForDay;

  @override
  Widget build(BuildContext context) {
    return DataCard(
      title:
          'Agenda • ${selectedDay.year}-${selectedDay.month.toString().padLeft(2, '0')}-${selectedDay.day.toString().padLeft(2, '0')}',
      icon: Icons.today_outlined,
      trailing: Text(
        '${rows.length}',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Events for selected day',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: onAddEventForDay,
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Add Event'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'No events on this day.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _FeedRowTile(
                    row: rows[i],
                    project: projectById[rows[i].projectId],
                    onOpenProjectSchedule: onOpenProjectSchedule,
                    onOpenProjectPunchlist: onOpenProjectPunchlist,
                    onEditEvent: onEditEvent,
                    onDeleteEvent: onDeleteEvent,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selectedDay,
    required this.rowsByDay,
    required this.onSelectDay,
  });

  final DateTime? day;
  final DateTime? selectedDay;
  final Map<String, List<_FeedRow>> rowsByDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final isEmpty = day == null;
    final isSelected =
        day != null && selectedDay != null && _sameDay(day!, selectedDay!);
    final count = day == null ? 0 : (rowsByDay[_dayKey(day!)]?.length ?? 0);
    final dayRows = day == null
        ? const <_FeedRow>[]
        : (rowsByDay[_dayKey(day!)] ?? const <_FeedRow>[]);
    final dotColors = _dotColors(dayRows);
    return Expanded(
      child: InkWell(
        onTap: isEmpty ? null : () => onSelectDay(day!),
        child: Container(
          height: 68,
          margin: const EdgeInsets.all(1),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.navy.withValues(alpha: 0.08)
                : AppColors.surface,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(4),
          ),
          child: isEmpty
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${day!.day}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (dotColors.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Wrap(
                          spacing: 3,
                          children: [
                            for (final color in dotColors.take(4))
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (count > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.navy.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$count item${count == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  List<Color> _dotColors(List<_FeedRow> rows) {
    final out = <Color>[];
    for (final row in rows) {
      final c = row.isPunchlist
          ? Colors.red.shade700
          : _eventTypeColor(row.tag);
      if (!out.any((e) => e.toARGB32() == c.toARGB32())) {
        out.add(c);
      }
    }
    return out;
  }
}

class _WeekListCard extends StatelessWidget {
  const _WeekListCard({
    required this.selectedDay,
    required this.rowsByDay,
    required this.projectById,
    required this.onPickDay,
    required this.onOpenProjectSchedule,
    required this.onOpenProjectPunchlist,
    required this.onEditEvent,
    required this.onDeleteEvent,
  });

  final DateTime selectedDay;
  final Map<String, List<_FeedRow>> rowsByDay;
  final Map<int, Project> projectById;
  final ValueChanged<DateTime> onPickDay;
  final ValueChanged<Project> onOpenProjectSchedule;
  final ValueChanged<Project> onOpenProjectPunchlist;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<CalendarEvent> onDeleteEvent;

  @override
  Widget build(BuildContext context) {
    final start = selectedDay.subtract(Duration(days: selectedDay.weekday % 7));
    final days = List.generate(
      7,
      (i) => DateTime(start.year, start.month, start.day + i),
    );
    return DataCard(
      title: 'Week View',
      icon: Icons.view_week_outlined,
      trailing: const Text(
        '7 days',
        style: TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            InkWell(
              onTap: () => onPickDay(days[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 120,
                      child: Text(
                        '${_monthAbbrev(_dayKey(days[i]))} ${days[i].day}, ${['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][i]}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${(rowsByDay[_dayKey(days[i])] ?? const []).length} item(s)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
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
  }
}

enum _CalendarViewMode { month, week, day }

class _Weekday extends StatelessWidget {
  const _Weekday(this.label);
  final String label;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.title,
    required this.rows,
    required this.projectById,
    required this.onOpenProjectSchedule,
    required this.onOpenProjectPunchlist,
    required this.onEditEvent,
    required this.onDeleteEvent,
  });
  final String title;
  final List<_FeedRow> rows;
  final Map<int, Project> projectById;
  final ValueChanged<Project> onOpenProjectSchedule;
  final ValueChanged<Project> onOpenProjectPunchlist;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<CalendarEvent> onDeleteEvent;

  @override
  Widget build(BuildContext context) {
    return DataCard(
      title: title,
      icon: Icons.event_outlined,
      trailing: Text(
        '${rows.length}',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _FeedRowTile(
              row: rows[i],
              project: projectById[rows[i].projectId],
              onOpenProjectSchedule: onOpenProjectSchedule,
              onOpenProjectPunchlist: onOpenProjectPunchlist,
              onEditEvent: onEditEvent,
              onDeleteEvent: onDeleteEvent,
            ),
          ],
        ],
      ),
    );
  }
}

class _FeedRowTile extends StatelessWidget {
  const _FeedRowTile({
    required this.row,
    required this.project,
    required this.onOpenProjectSchedule,
    required this.onOpenProjectPunchlist,
    required this.onEditEvent,
    required this.onDeleteEvent,
  });
  final _FeedRow row;
  final Project? project;
  final ValueChanged<Project> onOpenProjectSchedule;
  final ValueChanged<Project> onOpenProjectPunchlist;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<CalendarEvent> onDeleteEvent;

  @override
  Widget build(BuildContext context) {
    final color = row.isPunchlist
        ? Colors.red.shade700
        : _eventTypeColor(row.tag);
    return InkWell(
      onTap: project == null
          ? null
          : () {
              if (row.isPunchlist) {
                onOpenProjectPunchlist(project!);
              } else {
                onOpenProjectSchedule(project!);
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                border: Border.all(color: color.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                children: [
                  Text(
                    _monthAbbrev(row.dateIso),
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    _day(row.dateIso),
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
                      if (project != null && project!.projectNumber.isNotEmpty)
                        TagChip(
                          text: project!.projectNumber,
                          color: AppColors.navy,
                        ),
                      if (project != null && project!.projectNumber.isNotEmpty)
                        const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          row.title.isEmpty ? '(untitled)' : row.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TagChip(text: row.tag, color: color),
                    ],
                  ),
                  if (project != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        project!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (row.subLabel.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        row.subLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, height: 1.35),
                      ),
                    ),
                ],
              ),
            ),
            if (!row.isPunchlist) ...[
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (row.event == null) return;
                  if (value == 'edit') {
                    onEditEvent(row.event!);
                  } else if (value == 'delete') {
                    onDeleteEvent(row.event!);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ] else
              const Padding(
                padding: EdgeInsets.only(left: 4, top: 4),
                child: Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FeedRow {
  const _FeedRow({
    required this.projectId,
    required this.title,
    required this.dateIso,
    required this.tag,
    required this.subLabel,
    required this.isPunchlist,
    this.event,
  });

  factory _FeedRow.event(CalendarEvent event) => _FeedRow(
    projectId: event.projectId,
    title: event.title,
    dateIso: event.date,
    tag: event.eventType.isEmpty ? 'Event' : event.eventType,
    subLabel: event.time.isEmpty
        ? event.description
        : '${event.time}  •  ${event.description}'.trim(),
    isPunchlist: false,
    event: event,
  );

  factory _FeedRow.punchlist(PunchlistItem item) => _FeedRow(
    projectId: item.projectId,
    title: item.title,
    dateIso: item.dueDate,
    tag: 'Punchlist Due',
    subLabel:
        '${item.priority.isEmpty ? 'Priority N/A' : item.priority}  •  ${item.location.isEmpty ? 'No location' : item.location}',
    isPunchlist: true,
  );

  final int projectId;
  final String title;
  final String dateIso;
  final String tag;
  final String subLabel;
  final bool isPunchlist;
  final CalendarEvent? event;
}

Color _eventTypeColor(String t) {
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

String _monthKey(String iso) {
  if (iso.length < 10) return 'Unknown';
  final y = iso.substring(0, 4);
  final m = int.tryParse(iso.substring(5, 7)) ?? 0;
  const months = [
    '',
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return m >= 1 && m <= 12 ? '${months[m]} $y' : 'Unknown';
}

String _monthAbbrev(String iso) {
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

String _day(String iso) {
  if (iso.length < 10) return '—';
  return int.tryParse(iso.substring(8, 10))?.toString() ?? '—';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _monthName(int month) {
  const months = [
    '',
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return month >= 1 && month <= 12 ? months[month] : 'Unknown';
}
