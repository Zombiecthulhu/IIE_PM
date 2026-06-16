import 'toolbox_talk_topic.dart';

/// Splits topic text into an overview plus bullet lines (supports `-`, `*`, `•`, `1.`).
({String overview, List<String> bullets}) splitTopicBody(String raw) {
  final lines = raw.split('\n');
  final bullets = <String>[];
  final prose = <String>[];

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (_looksLikeBullet(trimmed)) {
      bullets.add(stripBulletPrefix(trimmed));
    } else {
      prose.add(trimmed);
    }
  }

  return (overview: prose.join('\n\n'), bullets: bullets);
}

/// One talking point per line; strips common list prefixes.
List<String> parseBulletLines(String raw) {
  if (raw.trim().isEmpty) return const [];
  return raw
      .split('\n')
      .map((l) => stripBulletPrefix(l.trim()))
      .where((l) => l.isNotEmpty)
      .toList();
}

bool _looksLikeBullet(String line) {
  final t = line.trimLeft();
  if (t.startsWith('- ') ||
      t.startsWith('* ') ||
      t.startsWith('• ') ||
      t.startsWith('– ')) {
    return true;
  }
  return RegExp(r'^\d+[\.\)]\s+').hasMatch(t);
}

String stripBulletPrefix(String line) {
  var t = line.trimLeft();
  for (final prefix in ['- ', '* ', '• ', '– ']) {
    if (t.startsWith(prefix)) {
      return t.substring(prefix.length).trim();
    }
  }
  final numMatch = RegExp(r'^\d+[\.\)]\s*').firstMatch(t);
  if (numMatch != null) {
    return t.substring(numMatch.end).trim();
  }
  return line.trim();
}

extension ToolboxTalkTopicPresenter on ToolboxTalkTopic {
  /// Short intro — full [description] when [keyPoints] is a separate field.
  String get presenterOverview {
    if (keyPoints.trim().isNotEmpty || discussionQuestions.trim().isNotEmpty) {
      return description.trim();
    }
    return splitTopicBody(description).overview;
  }

  /// Lines the presenter should cover (checkboxes in the app).
  List<String> get presenterKeyPoints {
    final dedicated = parseBulletLines(keyPoints);
    if (dedicated.isNotEmpty) return dedicated;
    return splitTopicBody(description).bullets;
  }

  List<String> get presenterDiscussionQuestions =>
      parseBulletLines(discussionQuestions);
}
