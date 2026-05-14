import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/project.dart';
import '../../models/time_entry_line.dart';
import '../../state/active_tab_provider.dart';
import '../../state/cross_project_providers.dart';
import '../../state/navigate_to_project.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

class TimeCardsPage extends ConsumerWidget {
  const TimeCardsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allTimeEntriesProvider);
    final byId = ref.watch(projectByIdProvider).valueOrNull ?? const {};

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allTimeEntriesProvider),
      ),
      data: (lines) {
        if (lines.isEmpty) {
          return const EmptyState(
            icon: Icons.access_time,
            title: 'No time entries yet',
          );
        }

        final reg = lines.fold<num>(0, (a, l) => a + l.regularHours);
        final ot = lines.fold<num>(0, (a, l) => a + l.overtimeHours);
        final total = reg + ot;
        final employees = <String>{
          for (final l in lines)
            if (l.employeeName.isNotEmpty) l.employeeName,
        };

        // Group by week (Mon→Sun) by line.date.
        final byWeek = <String, List<TimeEntryLine>>{};
        for (final l in lines) {
          byWeek.putIfAbsent(_weekKey(l.date), () => []).add(l);
        }
        final weeks = byWeek.keys.toList()..sort((a, b) => b.compareTo(a));

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 720 ? 4 : 2;
                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: cols,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: cols == 4 ? 2.6 : 2.4,
                  children: [
                    KpiTile(
                      icon: Icons.access_time,
                      label: 'Regular',
                      value: _fmt(reg),
                      color: AppColors.navy,
                    ),
                    KpiTile(
                      icon: Icons.update,
                      label: 'Overtime',
                      value: _fmt(ot),
                      color: AppColors.accent,
                    ),
                    KpiTile(
                      icon: Icons.functions,
                      label: 'Total Hours',
                      value: _fmt(total),
                    ),
                    KpiTile(
                      icon: Icons.people_outline,
                      label: 'Employees',
                      value: '${employees.length}',
                    ),
                  ],
                );
              }),
              const SizedBox(height: 12),
              for (final w in weeks) ...[
                _WeekCard(
                  weekKey: w,
                  rows: byWeek[w]!,
                  jobNumberFor: (id) => byId[id]?.projectNumber ?? '',
                  projectFor: (id) => byId[id],
                  onOpenProject: (project) => navigateToProjectTab(
                    ref,
                    project,
                    tab: ProjectTab.time,
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _fmt(num n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);

  static String _weekKey(String iso) {
    if (iso.length < 10) return iso.isEmpty ? 'Unknown date' : iso;
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    final monday = dt.subtract(Duration(days: dt.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    String f(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return 'Week of ${f(monday)} → ${f(sunday)}';
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.weekKey,
    required this.rows,
    required this.jobNumberFor,
    required this.projectFor,
    required this.onOpenProject,
  });

  final String weekKey;
  final List<TimeEntryLine> rows;
  final String Function(int) jobNumberFor;
  final Project? Function(int) projectFor;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final reg = rows.fold<num>(0, (a, l) => a + l.regularHours);
    final ot = rows.fold<num>(0, (a, l) => a + l.overtimeHours);
    return DataCard(
      title: weekKey,
      icon: Icons.calendar_view_week,
      trailing: Text(
        '${_fmt(reg)} reg  ·  ${_fmt(ot)} OT',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: _Header(),
          ),
          const Divider(height: 1),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _Row(
              line: rows[i],
              jobNumber: jobNumberFor(rows[i].projectId),
              project: projectFor(rows[i].projectId),
              onOpenProject: onOpenProject,
            ),
          ],
        ],
      ),
    );
  }

  static String _fmt(num n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);
}

class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 10.5,
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: const [
          SizedBox(width: 80, child: Text('DATE', style: style)),
          SizedBox(width: 90, child: Text('JOB #', style: style)),
          Expanded(flex: 4, child: Text('EMPLOYEE', style: style)),
          Expanded(flex: 2, child: Text('FOREMAN', style: style)),
          SizedBox(
              width: 60,
              child: Text('REG',
                  textAlign: TextAlign.right, style: style)),
          SizedBox(
              width: 60,
              child:
                  Text('OT', textAlign: TextAlign.right, style: style)),
          SizedBox(
              width: 60,
              child: Text('TOTAL',
                  textAlign: TextAlign.right, style: style)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.line,
    required this.jobNumber,
    required this.project,
    required this.onOpenProject,
  });
  final TimeEntryLine line;
  final String jobNumber;
  final Project? project;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final tappable = project != null;
    return InkWell(
      onTap: tappable ? () => onOpenProject(project!) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
          SizedBox(
            width: 80,
            child: Text(line.date.split('T').first,
                style: const TextStyle(fontSize: 12)),
          ),
          SizedBox(
            width: 90,
            child: jobNumber.isEmpty
                ? Text(
                    line.projectNumber.isEmpty ? '—' : line.projectNumber,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      jobNumber,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
          ),
          Expanded(
            flex: 4,
            child: Row(
              children: [
                if (line.isAbsent)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Text(
                      'ABSENT',
                      style: TextStyle(
                          color: AppColors.accent,
                          fontSize: 9,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                Expanded(
                  child: Text(
                    line.employeeName.isEmpty ? '—' : line.employeeName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              line.foreman.isEmpty ? '—' : line.foreman,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          SizedBox(
              width: 60,
              child: Text('${line.regularHours}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12))),
          SizedBox(
              width: 60,
              child: Text('${line.overtimeHours}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12))),
          SizedBox(
              width: 60,
              child: Text('${line.totalHours}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700))),
          if (tappable) ...[
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right,
                size: 16, color: AppColors.textSecondary),
          ],
          ],
        ),
      ),
    );
  }
}
