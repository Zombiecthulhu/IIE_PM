import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../models/toolbox_talk.dart';
import '../../../state/project_data_providers.dart';
import 'empty_state.dart';
import 'toolbox_talk_form.dart';
import 'toolbox_talk_topics_sheet.dart';
import 'toolbox_talk_view_dialog.dart';

class ToolboxTalksPanel extends ConsumerWidget {
  const ToolboxTalksPanel({
    super.key,
    required this.project,
    required this.onBack,
  });

  final Project project;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(toolboxTalksByProjectProvider(project.id));

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () =>
            ref.invalidate(toolboxTalksByProjectProvider(project.id)),
      ),
      data: (talks) {
        return Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Toolbar(
                  onBack: onBack,
                  count: talks.length,
                  onBrowseTopics: () =>
                      ToolboxTalkTopicsSheet.show(context, project),
                ),
                Expanded(
                  child: talks.isEmpty
                      ? EmptyState(
                          icon: Icons.record_voice_over_outlined,
                          title: 'No toolbox talks yet',
                          subtitle:
                              'Record safety meetings and attendance for ${project.projectNumber}.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                          itemCount: talks.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) => _TalkCard(
                            talk: talks[i],
                            project: project,
                          ),
                        ),
                ),
              ],
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                heroTag: 'toolbox-talks-${project.id}',
                onPressed: () => _newTalk(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Give Talk'),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _newTalk(BuildContext context, WidgetRef ref) async {
    final ok = await ToolboxTalkFormDialog.show(context, project);
    if (ok == true) {
      ref.invalidate(toolboxTalksByProjectProvider(project.id));
    }
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.onBack,
    required this.count,
    required this.onBrowseTopics,
  });
  final VoidCallback onBack;
  final int count;
  final VoidCallback onBrowseTopics;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back to Tools',
            onPressed: onBack,
          ),
          const Text(
            'Toolbox Talks',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const Spacer(),
          Text(
            '$count recorded',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onBrowseTopics,
            icon: const Icon(Icons.menu_book_outlined, size: 16),
            label: const Text('Topics'),
          ),
        ],
      ),
    );
  }
}

class _TalkCard extends StatelessWidget {
  const _TalkCard({required this.talk, required this.project});
  final ToolboxTalk talk;
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: () => ToolboxTalkViewDialog.show(
          context,
          project: project,
          talk: talk,
        ),
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.record_voice_over_outlined,
                  size: 20,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      talk.topicTitle.isEmpty ? 'Toolbox Talk' : talk.topicTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _metaLine(talk),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  static String _metaLine(ToolboxTalk talk) {
    final parts = <String>[_prettyDate(talk.date)];
    if (talk.presentedBy.isNotEmpty) parts.add(talk.presentedBy);
    parts.add('${talk.attendees.length} attendee${talk.attendees.length == 1 ? '' : 's'}');
    return parts.join(' · ');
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
