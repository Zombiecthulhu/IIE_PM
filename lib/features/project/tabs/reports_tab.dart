import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/daily_report.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/daily_report_form.dart';
import '../widgets/daily_report_view_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/file_thumbnail.dart';

class ReportsTab extends ConsumerWidget {
  const ReportsTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(reportsByProjectProvider(project.id));

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(reportsByProjectProvider(project.id)),
      ),
      data: (reports) {
        return Stack(
          children: [
            if (reports.isEmpty)
              EmptyState(
                icon: Icons.assessment_outlined,
                title: 'No daily reports submitted yet',
                subtitle:
                    'Tap "New Report" to submit one for ${project.projectNumber}.',
              )
            else
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${reports.length} report${reports.length == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final r in reports) ...[
                      _ReportCard(report: r, project: project),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                heroTag: 'reports-${project.id}',
                onPressed: () => _newReport(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('New Report'),
              ),
            ),
          ],
        );
      },
    );
  }

  void _newReport(BuildContext context, WidgetRef ref) async {
    final ok = await DailyReportFormDialog.show(context, project);
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Daily report saved for ${project.projectNumber}'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    }
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.project});
  final DailyReport report;
  final Project project;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => DailyReportViewDialog.show(
          context,
          project: project,
          report: r,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  children: [
                    Text(_monthAbbrev(r.date),
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8)),
                    Text(_day(r.date),
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.0)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.workPerformed.isEmpty
                          ? '(no work performed text)'
                          : r.workPerformed,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (r.weather.isNotEmpty)
                          _miniStat(
                            Icons.wb_sunny_outlined,
                            '${r.weather}${r.temperature.isEmpty ? '' : ' · ${r.temperature}'}',
                          ),
                        _miniStat(Icons.people_outline,
                            '${r.manpower} on site'),
                        _miniStat(Icons.percent,
                            '${r.percentComplete}% complete'),
                        if (r.photos.isNotEmpty)
                          _miniStat(Icons.photo_library_outlined,
                              '${r.photos.length} photo${r.photos.length == 1 ? '' : 's'}'),
                        if (r.submittedBy.isNotEmpty)
                          _miniStat(Icons.person_outline, r.submittedBy),
                      ],
                    ),
                  ],
                ),
              ),
              if (r.photos.isNotEmpty) ...[
                const SizedBox(width: 8),
                FileThumbnail(
                  file: r.photos.first,
                  size: 56,
                  onTap: () => DailyReportViewDialog.show(
                    context,
                    project: project,
                    report: r,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right,
                  color: AppColors.textSecondary, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniStat(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.border),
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
