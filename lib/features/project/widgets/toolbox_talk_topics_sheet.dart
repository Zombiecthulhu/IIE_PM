import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../models/toolbox_talk_topic.dart';
import '../../../models/toolbox_talk_topic_content.dart';
import '../../../state/project_data_providers.dart';
import 'toolbox_talk_form.dart';
import 'toolbox_talk_presenter_guide.dart';

/// Browse safety topics and open the presenter flow for any topic.
class ToolboxTalkTopicsSheet extends ConsumerWidget {
  const ToolboxTalkTopicsSheet({super.key, required this.project});

  final Project project;

  static Future<void> show(BuildContext context, Project project) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ToolboxTalkTopicsSheet(project: project),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(toolboxTalkTopicsProvider);
    final height = MediaQuery.sizeOf(context).height * 0.88;

    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Safety topic library',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Each topic includes talking points for the presenter. '
              'Manage content in Baserow table 789.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (topics) {
                if (topics.isEmpty) {
                  return const Center(
                    child: Text('No topics yet — add rows to table 789.'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: topics.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) =>
                      _TopicTile(project: project, topic: topics[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicTile extends StatefulWidget {
  const _TopicTile({required this.project, required this.topic});
  final Project project;
  final ToolboxTalkTopic topic;

  @override
  State<_TopicTile> createState() => _TopicTileState();
}

class _TopicTileState extends State<_TopicTile> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    final pointCount = topic.presenterKeyPoints.length;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topic.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (topic.category.isNotEmpty) topic.category,
                            if (pointCount > 0) '$pointCount key points',
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: ToolboxTalkPresenterGuide(
                topic: topic,
                compact: true,
                interactive: false,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () async {
                  await ToolboxTalkFormDialog.show(
                    context,
                    widget.project,
                    initialTopicId: topic.id,
                  );
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.mic_outlined, size: 18),
                label: const Text('Give this talk'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
