import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../state/project_tab_permissions.dart';
import '../widgets/project_hours_fields.dart';

/// Summary tab — surfaces real Baserow data so the wiring is visible.
class SummaryTab extends ConsumerWidget {
  const SummaryTab({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showFinancial = ref.watch(canViewProjectFinancialsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(project: project),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= 980;
            final cards = [
              _ProjectInfoCard(
                project: project,
                showFinancial: showFinancial,
              ),
              if (showFinancial) _FinancialCard(project: project),
              _ScheduleCard(project: project),
            ];
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    Expanded(child: cards[i]),
                    if (i < cards.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            }
            return Column(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  cards[i],
                  if (i < cards.length - 1) const SizedBox(height: 12),
                ],
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'JOB #',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Icon(Icons.work_outline,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.7)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      project.projectNumber.isEmpty
                          ? '—'
                          : project.projectNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 28,
                        color: AppColors.navy,
                        height: 1.0,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    project.name.isEmpty ? '(no name)' : project.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _Chip(
                        text: project.status.isEmpty ? '—' : project.status,
                        color: AppColors.statusActive,
                      ),
                      _Chip(
                        text: project.contractType.isEmpty
                            ? '—'
                            : project.contractType,
                        color: AppColors.accent,
                      ),
                      if (project.clientDisplay != '—')
                        _Chip(
                          text: project.clientDisplay,
                          color: AppColors.textSecondary,
                        ),
                    ],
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

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.rows});
  final String title;
  final IconData icon;
  final List<Widget> rows;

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
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 6),
            ...rows,
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectInfoCard extends StatelessWidget {
  const _ProjectInfoCard({
    required this.project,
    required this.showFinancial,
  });
  final Project project;
  final bool showFinancial;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Project Info',
      icon: Icons.info_outline,
      rows: [
        _Row('Client', project.clientDisplay),
        _Row('Project Manager', project.pmDisplay),
        _Row('Contact', project.contactDisplay),
        _Row('Location', project.locationDisplay),
        _Row('Work Order #', project.workOrder),
        if (showFinancial) _Row('Payscale', project.payscale),
      ],
    );
  }
}

class _FinancialCard extends StatelessWidget {
  const _FinancialCard({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Financial',
      icon: Icons.attach_money,
      rows: [
        _Row('Contract Type', project.contractType),
        _Row('Contract Amount',
            project.contractAmount.isEmpty ? '—' : '\$${project.contractAmount}'),
        _Row('Purchase Order #', project.purchaseOrder),
        _Row('Material?', project.hasMaterial ? 'Yes' : 'No'),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Schedule & Hours',
      icon: Icons.event_outlined,
      rows: [
        _Row('Start Date', project.startDate),
        _Row('Target Completion', project.targetCompletionDate),
        ProjectHoursFields(project: project),
      ],
    );
  }
}
