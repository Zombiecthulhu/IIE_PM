import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../state/project_tab_permissions.dart';
import '../widgets/data_card.dart';
import '../widgets/file_thumbnail.dart';
import '../widgets/project_hours_fields.dart';

/// Read-only project detail form: every field on table 749 grouped into
/// human-readable sections.
class DetailsTab extends ConsumerWidget {
  const DetailsTab({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showFinancial = ref.watch(canViewProjectFinancialsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 980;
        final left = [
          _identityCard(),
          const SizedBox(height: 12),
          _scheduleCard(showFinancial: showFinancial),
          const SizedBox(height: 12),
          _locationCard(),
        ];
        final right = [
          if (showFinancial) ...[
            _financialCard(),
            const SizedBox(height: 12),
          ],
          _flagsCard(),
          const SizedBox(height: 12),
          _photosCard(context),
        ];
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: left)),
              const SizedBox(width: 12),
              Expanded(child: Column(children: right)),
            ],
          );
        }
        return Column(children: [...left, const SizedBox(height: 12), ...right]);
      }),
    );
  }

  Widget _identityCard() => DataCard(
        title: 'Identity',
        icon: Icons.badge_outlined,
        child: Column(
          children: [
            FieldRow('Project #', project.projectNumber),
            FieldRow('Project Name', project.name),
            FieldRow('Status', project.status),
            FieldRow('Client', project.clientDisplay),
            FieldRow('Project Manager', project.pmDisplay),
            FieldRow('Contact', project.contactDisplay),
            FieldRow('Work Order #', project.workOrder),
            if (project.description.isNotEmpty)
              FieldRow('Description', project.description),
          ],
        ),
      );

  Widget _scheduleCard({required bool showFinancial}) => DataCard(
        title: 'Schedule & Hours',
        icon: Icons.event_outlined,
        child: Column(
          children: [
            FieldRow('Start Date', project.startDate),
            FieldRow('Target Completion', project.targetCompletionDate),
            ProjectHoursFields(project: project, useFieldRow: true),
            if (showFinancial) FieldRow('Payscale', project.payscale),
          ],
        ),
      );

  Widget _financialCard() => DataCard(
        title: 'Financial',
        icon: Icons.attach_money,
        child: Column(
          children: [
            FieldRow('Contract Type', project.contractType),
            FieldRow('Contract Amount',
                project.contractAmount.isEmpty ? '' : '\$${project.contractAmount}'),
            FieldRow('Material?', project.hasMaterial ? 'Yes' : 'No'),
            FieldRow('Purchase Order #', project.purchaseOrder),
            FieldRow('Linked Quotes',
                project.quoteIds.isEmpty ? '' : project.quoteIds.length.toString()),
          ],
        ),
      );

  Widget _locationCard() => DataCard(
        title: 'Location',
        icon: Icons.place_outlined,
        child: Column(
          children: [
            FieldRow('City', project.city),
            FieldRow('State', project.state),
          ],
        ),
      );

  Widget _flagsCard() => DataCard(
        title: 'Flags',
        icon: Icons.flag_outlined,
        child: Column(
          children: [
            FieldRow('2026 AO Outage Work',
                project.hasOutageWork ? 'Yes' : 'No'),
            FieldRow('Job Folder', project.hasJobFolder ? 'Yes' : 'No'),
          ],
        ),
      );

  Widget _photosCard(BuildContext context) {
    return DataCard(
      title: 'Photos',
      icon: Icons.photo_library_outlined,
      trailing: Text(
        '${project.photos.length}',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: project.photos.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No photos attached.',
                style: TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            )
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in project.photos)
                  FileThumbnail(
                    file: f,
                    size: 84,
                    onTap: () => FullscreenImageViewer.show(context, f),
                  ),
              ],
            ),
    );
  }
}
