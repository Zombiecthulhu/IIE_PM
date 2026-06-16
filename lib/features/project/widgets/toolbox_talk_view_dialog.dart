import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../models/toolbox_talk.dart';
import '../../../models/toolbox_talk_topic.dart';
import '../../../state/project_data_providers.dart';
import 'toolbox_talk_pdf.dart';
import 'toolbox_talk_presenter_guide.dart';

class ToolboxTalkViewDialog extends ConsumerWidget {
  const ToolboxTalkViewDialog({
    super.key,
    required this.project,
    required this.talk,
  });

  final Project project;
  final ToolboxTalk talk;

  static Future<void> show(
    BuildContext context, {
    required Project project,
    required ToolboxTalk talk,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ToolboxTalkViewDialog(project: project, talk: talk),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topicsAsync = ref.watch(toolboxTalkTopicsProvider);
    ToolboxTalkTopic? resolvedTopic;
    if (topicsAsync.hasValue) {
      for (final t in topicsAsync.requireValue) {
        if (t.id == talk.topicId) {
          resolvedTopic = t;
          break;
        }
      }
    }

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(talk: talk, project: project),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (resolvedTopic != null) ...[
                      ToolboxTalkPresenterGuide(
                        topic: resolvedTopic,
                        compact: true,
                        interactive: false,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (talk.presentedBy.isNotEmpty)
                      _Field('Presented by', talk.presentedBy),
                    if (talk.location.isNotEmpty)
                      _Field('Location', talk.location),
                    if (talk.notes.isNotEmpty) _Field('Session notes', talk.notes),
                    const SizedBox(height: 8),
                    Text(
                      'Attendees (${talk.attendees.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (talk.attendees.isEmpty)
                      const Text(
                        'No attendees recorded.',
                        style: TextStyle(fontSize: 12),
                      )
                    else
                      ...talk.attendees.map(
                        (name) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              const Icon(Icons.person_outline,
                                  size: 14, color: AppColors.textSecondary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  name,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => printToolboxTalkPdf(
                      project: project,
                      talk: talk,
                      topic: resolvedTopic,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Export PDF'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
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
  const _Header({required this.talk, required this.project});
  final ToolboxTalk talk;
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          const Icon(Icons.record_voice_over_outlined,
              size: 20, color: AppColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  talk.topicTitle.isEmpty ? 'Toolbox Talk' : talk.topicTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                Text(
                  '${_prettyDate(talk.date)} · ${project.projectNumber}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _prettyDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso.isEmpty ? '—' : iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
