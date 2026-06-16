import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../models/project_hours.dart';
import '../../../state/project_data_providers.dart';
import 'data_card.dart';

/// Budgeted / logged / remaining hours from time entry lines (766).
class ProjectHoursFields extends ConsumerWidget {
  const ProjectHoursFields({
    super.key,
    required this.project,
    this.useFieldRow = false,
  });

  final Project project;
  final bool useFieldRow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(timeByProjectProvider(project.id));

    return async.when(
      loading: () => _rows(
        logged: '…',
        remaining: '…',
        remainingColor: null,
      ),
      error: (_, __) => _rows(
        logged: '—',
        remaining: '—',
        remainingColor: null,
      ),
      data: (lines) {
        final hours = projectHoursSummary(
          budgetedHours: project.budgetedHours,
          lines: lines,
        );
        return _rows(
          logged: formatProjectHours(hours.loggedHours),
          remaining: formatProjectHours(hours.remainingHours),
          remainingColor: hours.isOverBudget ? Colors.red.shade700 : null,
        );
      },
    );
  }

  Widget _rows({
    required String logged,
    required String remaining,
    Color? remainingColor,
  }) {
    final budget = formatProjectHours(project.budgetedHours);
    if (useFieldRow) {
      return Column(
        children: [
          FieldRow('Budgeted Hours', budget),
          FieldRow('Logged Hours', logged),
          FieldRow(
            'Remaining',
            remaining,
            valueColor: remainingColor,
          ),
        ],
      );
    }
    return Column(
      children: [
        _SummaryRow('Budgeted Hours', budget),
        _SummaryRow('Logged Hours', logged),
        _SummaryRow(
          'Remaining',
          remaining,
          valueColor: remainingColor,
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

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
              style: TextStyle(
                fontSize: 12.5,
                color: valueColor ?? AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
