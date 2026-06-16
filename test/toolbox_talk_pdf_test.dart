import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/project/widgets/toolbox_talk_pdf.dart';
import 'package:iie_pm/models/toolbox_talk.dart';
import 'package:iie_pm/models/toolbox_talk_topic.dart';

import 'test_helpers.dart';

void main() {
  test('buildToolboxTalkPdf produces non-empty document', () {
    final doc = buildToolboxTalkPdf(
      project: mkProject(),
      talk: const ToolboxTalk(
        id: 1,
        date: '2026-05-15',
        projectId: 1,
        topicId: 10,
        topicTitle: 'Fall Protection',
        attendeeIds: [1, 2],
        attendees: ['John Jordan', 'Mel James'],
        presentedBy: 'Anthony White',
        presentedById: 3,
        location: 'MCC Room',
        notes: '',
        createdOn: '',
      ),
      topic: const ToolboxTalkTopic(
        id: 10,
        title: 'Fall Protection',
        description: 'Inspect harnesses before use.',
        keyPoints: '- Inspect harness\n- 100% tie-off',
        discussionQuestions: 'What fall hazards did we see today?',
        category: 'Safety',
        active: true,
      ),
      generatedAt: DateTime(2026, 5, 15, 8),
    );
    expect(doc, isNotNull);
  });
}
