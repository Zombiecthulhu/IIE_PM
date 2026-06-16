import 'baserow_parsing.dart';

/// Row in Toolbox Talk Topics (789).
class ToolboxTalkTopic {
  const ToolboxTalkTopic({
    required this.id,
    required this.title,
    required this.description,
    required this.keyPoints,
    required this.discussionQuestions,
    required this.category,
    required this.active,
  });

  final int id;
  final String title;
  final String description;
  final String keyPoints;
  final String discussionQuestions;
  final String category;
  final bool active;

  factory ToolboxTalkTopic.fromJson(Map<String, dynamic> json) {
    return ToolboxTalkTopic(
      id: asInt(json['id']),
      title: asString(json['Topic']),
      description: asString(json['Description']),
      keyPoints: asString(json['Key Points']),
      discussionQuestions: asString(json['Discussion Questions']),
      category: asString(json['Category']),
      active: json['Active'] == null ? true : asBool(json['Active']),
    );
  }
}
