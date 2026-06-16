import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/daily_report.dart';
import '../../../models/project.dart';
import 'file_thumbnail.dart';

import 'daily_report_pdf.dart';

/// Read-only modal that surfaces every field on a [DailyReport] including a
/// photo gallery. This is the "view" experience users open from the Reports
/// tab — separate from the inline expandable summary card.
class DailyReportViewDialog extends StatelessWidget {
  const DailyReportViewDialog({
    super.key,
    required this.project,
    required this.report,
  });

  final Project project;
  final DailyReport report;

  static Future<void> show(
    BuildContext context, {
    required Project project,
    required DailyReport report,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => DailyReportViewDialog(project: project, report: report),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(project: project, report: report),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatStrip(report: report),
                    const SizedBox(height: 16),
                    if (report.workPerformed.isNotEmpty)
                      _Block(
                          label: 'Work Performed',
                          value: report.workPerformed),
                    if (report.materialDelivered.isNotEmpty)
                      _Block(
                          label: 'Material Delivered',
                          value: report.materialDelivered),
                    if (report.equipmentUsed.isNotEmpty)
                      _Block(
                          label: 'Equipment Used',
                          value: report.equipmentUsed),
                    if (report.crew.isNotEmpty)
                      _Block(label: 'Crew', value: report.crew.join(', ')),
                    if (report.workHours.isNotEmpty)
                      _Block(label: 'Work Hours', value: report.workHours),
                    if (report.visitors.isNotEmpty)
                      _Block(label: 'Visitors', value: report.visitors),
                    if (report.safetyIncidents.isNotEmpty)
                      _Block(
                          label: 'Safety Incidents',
                          value: report.safetyIncidents),
                    if (report.delays.isNotEmpty)
                      _Block(
                          label: 'Delays / Issues', value: report.delays),
                    if (report.notes.isNotEmpty)
                      _Block(label: 'Notes', value: report.notes),
                    if (report.photos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _PhotosSection(photos: report.photos),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  if (report.submittedBy.isNotEmpty)
                    Expanded(
                      child: Text(
                        'Submitted by ${report.submittedBy}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () => printDailyReportPdf(
                      project: project,
                      report: report,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('Print PDF'),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Close'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.project, required this.report});
  final Project project;
  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 60,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              children: [
                Text(_monthAbbrev(report.date),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    )),
                Text(_day(report.date),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    )),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_pretty(report.date),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    )),
                Text('${project.projectNumber}  ·  ${project.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    )),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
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

  static String _pretty(String iso) {
    if (iso.length < 10) return iso;
    final y = iso.substring(0, 4);
    final m = int.tryParse(iso.substring(5, 7)) ?? 0;
    final d = int.tryParse(iso.substring(8, 10)) ?? 0;
    const months = [
      '', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final mn = m >= 1 && m <= 12 ? months[m] : '';
    return '$mn $d, $y';
  }
}

class _StatStrip extends StatelessWidget {
  const _StatStrip({required this.report});
  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    final stats = <_StatTile>[];
    if (report.weather.isNotEmpty || report.temperature.isNotEmpty) {
      stats.add(_StatTile(
        icon: Icons.wb_sunny_outlined,
        label: 'Weather',
        value: [report.weather, report.temperature]
            .where((s) => s.isNotEmpty)
            .join(' · '),
      ));
    }
    stats.add(_StatTile(
      icon: Icons.people_outline,
      label: 'Manpower',
      value: '${report.manpower}',
    ));
    stats.add(_StatTile(
      icon: Icons.percent,
      label: '% Complete',
      value: '${report.percentComplete}%',
    ));
    if (report.photos.isNotEmpty) {
      stats.add(_StatTile(
        icon: Icons.photo_library_outlined,
        label: 'Photos',
        value: '${report.photos.length}',
      ));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final s in stats) s],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.navy),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4)),
              Text(value.isEmpty ? '—' : value,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4)),
          const SizedBox(height: 2),
          SelectableText(
            value,
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _PhotosSection extends StatelessWidget {
  const _PhotosSection({required this.photos});
  final List<FileEntry> photos;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.photo_library_outlined,
                size: 14, color: AppColors.navy),
            const SizedBox(width: 6),
            Text('Photos · ${photos.length}',
                style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4)),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, c) {
          final tile = c.maxWidth >= 640 ? 132.0 : 96.0;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in photos)
                FileThumbnail(
                  file: f,
                  size: tile,
                  onTap: () => FullscreenImageViewer.show(context, f),
                ),
            ],
          );
        }),
      ],
    );
  }
}
