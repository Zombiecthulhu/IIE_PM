import 'baserow_parsing.dart';
import '../core/constants.dart';

/// Row in Toolbox Talks (790) — a dated safety meeting on a project.
class ToolboxTalk {
  const ToolboxTalk({
    required this.id,
    required this.date,
    required this.projectId,
    required this.topicId,
    required this.topicTitle,
    required this.attendeeIds,
    required this.attendees,
    required this.presentedBy,
    required this.presentedById,
    required this.location,
    required this.notes,
    required this.createdOn,
  });

  final int id;
  final String date;
  final int projectId;
  final int topicId;
  final String topicTitle;
  final List<int> attendeeIds;
  final List<String> attendees;
  final String presentedBy;
  final int presentedById;
  final String location;
  final String notes;
  final String createdOn;

  factory ToolboxTalk.fromJson(Map<String, dynamic> json) {
    return ToolboxTalk(
      id: asInt(json['id']),
      date: asString(json[AppConstants.toolboxTalkDateFieldName]),
      projectId: _projectIdFromJson(json),
      topicId: firstLinkId(json['Topic']),
      topicTitle: firstLinkValue(json['Topic']),
      attendeeIds: linkIds(json['Attendees']),
      attendees: linkValues(json['Attendees']),
      presentedBy: firstLinkValue(json['Presented By']),
      presentedById: firstLinkId(json['Presented By']),
      location: asString(json['Location']),
      notes: asString(json['Notes']),
      createdOn: asString(json['Created on']),
    );
  }

  static int _projectIdFromJson(Map<String, dynamic> json) {
    for (final key in [
      AppConstants.toolboxTalkProjectFieldName,
      'Job #',
    ]) {
      final id = firstLinkId(json[key]);
      if (id != 0) return id;
    }
    return 0;
  }
}
