import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/models/toolbox_talk_topic.dart';
import 'package:iie_pm/models/toolbox_talk_topic_content.dart';

void main() {
  group('parseBulletLines', () {
    test('strips common list prefixes', () {
      const raw = '''
- Inspect harness before use
* 100% tie-off above 6 ft
1. Report damaged equipment
• Keep work area clear
''';
      expect(parseBulletLines(raw), [
        'Inspect harness before use',
        '100% tie-off above 6 ft',
        'Report damaged equipment',
        'Keep work area clear',
      ]);
    });
  });

  group('ToolboxTalkTopicPresenter', () {
    test('uses Key Points field when present', () {
      const topic = ToolboxTalkTopic(
        id: 1,
        title: 'LOTO',
        description: 'Overview paragraph only.',
        keyPoints: '- Verify zero energy\n- Apply locks',
        discussionQuestions: 'What energized equipment is nearby?',
        category: 'Electrical',
        active: true,
      );
      expect(topic.presenterOverview, 'Overview paragraph only.');
      expect(topic.presenterKeyPoints, [
        'Verify zero energy',
        'Apply locks',
      ]);
      expect(
        topic.presenterDiscussionQuestions,
        ['What energized equipment is nearby?'],
      );
    });

    test('parses bullets from Description when Key Points empty', () {
      const topic = ToolboxTalkTopic(
        id: 2,
        title: 'Falls',
        description: '''
Falls are a leading cause of injury.

- Inspect anchor points
- Use guardrails when possible
''',
        keyPoints: '',
        discussionQuestions: '',
        category: '',
        active: true,
      );
      expect(topic.presenterOverview, contains('Falls are a leading'));
      expect(topic.presenterKeyPoints, [
        'Inspect anchor points',
        'Use guardrails when possible',
      ]);
    });
  });
}
