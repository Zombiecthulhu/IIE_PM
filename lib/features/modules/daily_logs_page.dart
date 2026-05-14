import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/daily_report.dart';
import '../../models/project.dart';
import '../../state/active_tab_provider.dart';
import '../../state/cross_project_providers.dart';
import '../../state/navigate_to_project.dart';
import '../project/widgets/daily_report_view_dialog.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

class DailyLogsPage extends ConsumerWidget {
  const DailyLogsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(allDailyReportsProvider);
    final projectsAsync = ref.watch(projectByIdProvider);

    return reportsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allDailyReportsProvider),
      ),
      data: (reports) {
        if (reports.isEmpty) {
          return const EmptyState(
            icon: Icons.event_note_outlined,
            title: 'No daily reports submitted yet',
            subtitle:
                'Reports submitted by foremen across any project will list here.',
          );
        }
        final byId = projectsAsync.valueOrNull ?? const {};
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '${reports.length} reports',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh, size: 16),
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        ref.invalidate(allDailyReportsProvider),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final r in reports) ...[
                _ReportCard(
                  report: r,
                  project: byId[r.projectId],
                  onOpenProject: byId[r.projectId] == null
                      ? null
                      : () => navigateToProjectTab(
                            ref,
                            byId[r.projectId]!,
                            tab: ProjectTab.reports,
                          ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.project,
    required this.onOpenProject,
  });

  final DailyReport report;
  final Project? project;
  final VoidCallback? onOpenProject;

  @override
  Widget build(BuildContext context) {
    final jobNumber = project?.projectNumber ?? '';
    final projectName = project?.name ?? '';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: project == null
            ? null
            : () => DailyReportViewDialog.show(
                  context,
                  project: project!,
                  report: report,
                ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateBlock(date: report.date),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (jobNumber.isNotEmpty)
                          TagChip(
                            text: jobNumber,
                            color: AppColors.navy,
                          ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            projectName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (onOpenProject != null)
                          TextButton.icon(
                            onPressed: onOpenProject,
                            icon: const Icon(Icons.open_in_new, size: 14),
                            label: const Text('Open',
                                style: TextStyle(fontSize: 11)),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              minimumSize: const Size(0, 28),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 4),
                  Text(
                    report.workPerformed.isEmpty
                        ? '(no work-performed text)'
                        : report.workPerformed,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, height: 1.35),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (report.weather.isNotEmpty)
                        _mini(
                          Icons.wb_sunny_outlined,
                          '${report.weather}${report.temperature.isEmpty ? '' : ' · ${report.temperature}'}',
                        ),
                      _mini(Icons.people_outline,
                          '${report.manpower} on site'),
                      _mini(Icons.percent,
                          '${report.percentComplete}% complete'),
                      if (report.photos.isNotEmpty)
                        _mini(Icons.photo_library_outlined,
                            '${report.photos.length} photos'),
                      if (report.submittedBy.isNotEmpty)
                        _mini(
                            Icons.person_outline, report.submittedBy),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _mini(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}

class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.date});
  final String date;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          Text(
            _monthAbbrev(date),
            style: const TextStyle(
                color: AppColors.navy,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8),
          ),
          Text(
            _day(date),
            style: const TextStyle(
                color: AppColors.navy,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.0),
          ),
        ],
      ),
    );
  }

  static String _monthAbbrev(String iso) {
    if (iso.length < 10) return '—';
    final m = int.tryParse(iso.substring(5, 7)) ?? 0;
    const months = [
      '', 'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
    ];
    return m >= 1 && m <= 12 ? months[m] : '—';
  }

  static String _day(String iso) {
    if (iso.length < 10) return '—';
    return int.tryParse(iso.substring(8, 10))?.toString() ?? '—';
  }
}
