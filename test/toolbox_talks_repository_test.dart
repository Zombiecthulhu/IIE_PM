import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/data/toolbox_talks_repository.dart';
import 'package:iie_pm/models/toolbox_talk.dart';

void main() {
  group('ToolboxTalksRepository.filterAndSortByProject', () {
    const talkA = ToolboxTalk(
      id: 1,
      date: '2026-05-01',
      projectId: 96,
      topicId: 1,
      topicTitle: 'LOTO',
      attendeeIds: const [],
      attendees: const [],
      presentedBy: '',
      presentedById: 0,
      location: '',
      notes: '',
      createdOn: '',
    );
    const talkB = ToolboxTalk(
      id: 2,
      date: '2026-05-10',
      projectId: 96,
      topicId: 2,
      topicTitle: 'Fall Protection',
      attendeeIds: const [],
      attendees: const [],
      presentedBy: '',
      presentedById: 0,
      location: '',
      notes: '',
      createdOn: '',
    );
    const otherProject = ToolboxTalk(
      id: 3,
      date: '2026-05-12',
      projectId: 12,
      topicId: 1,
      topicTitle: 'LOTO',
      attendeeIds: const [],
      attendees: const [],
      presentedBy: '',
      presentedById: 0,
      location: '',
      notes: '',
      createdOn: '',
    );

    test('filters by project and sorts newest first', () {
      final out = ToolboxTalksRepository.filterAndSortByProject(
        [talkA, otherProject, talkB],
        96,
      );
      expect(out.map((t) => t.id).toList(), [2, 1]);
    });
  });
}
