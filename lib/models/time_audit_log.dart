import 'baserow_parsing.dart';

enum TimeAuditAction { create, update, delete, correct }

enum TimeAuditEntity { signIn, timeSheet, timeLine }

TimeAuditAction timeAuditActionFromString(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'update':
      return TimeAuditAction.update;
    case 'delete':
      return TimeAuditAction.delete;
    case 'correct':
      return TimeAuditAction.correct;
    default:
      return TimeAuditAction.create;
  }
}

TimeAuditEntity timeAuditEntityFromString(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'time sheet':
      return TimeAuditEntity.timeSheet;
    case 'time line':
      return TimeAuditEntity.timeLine;
    default:
      return TimeAuditEntity.signIn;
  }
}

String timeAuditActionLabel(TimeAuditAction a) {
  switch (a) {
    case TimeAuditAction.create:
      return 'Create';
    case TimeAuditAction.update:
      return 'Update';
    case TimeAuditAction.delete:
      return 'Delete';
    case TimeAuditAction.correct:
      return 'Correct';
  }
}

String timeAuditEntityLabel(TimeAuditEntity e) {
  switch (e) {
    case TimeAuditEntity.signIn:
      return 'Sign-In';
    case TimeAuditEntity.timeSheet:
      return 'Time Sheet';
    case TimeAuditEntity.timeLine:
      return 'Time Line';
  }
}

class TimeAuditLogEntry {
  const TimeAuditLogEntry({
    required this.id,
    required this.timestamp,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.entity,
    required this.entityRowId,
    required this.summary,
    required this.beforeJson,
    required this.afterJson,
    required this.reason,
  });

  final int id;
  final String timestamp;
  final int actorId;
  final String actorName;
  final TimeAuditAction action;
  final TimeAuditEntity entity;
  final int entityRowId;
  final String summary;
  final String beforeJson;
  final String afterJson;
  final String reason;

  factory TimeAuditLogEntry.fromJson(Map<String, dynamic> json) {
    return TimeAuditLogEntry(
      id: asInt(json['id']),
      timestamp: asString(json['Timestamp']),
      actorId: firstLinkId(json['Actor']),
      actorName: firstLinkValue(json['Actor']),
      action: timeAuditActionFromString(asString(json['Action'])),
      entity: timeAuditEntityFromString(asString(json['Entity'])),
      entityRowId: asInt(json['Entity Row ID']),
      summary: asString(json['Summary']),
      beforeJson: asString(json['Before']),
      afterJson: asString(json['After']),
      reason: asString(json['Reason']),
    );
  }
}

class TimeAuditLogInput {
  const TimeAuditLogInput({
    required this.timestampIso,
    required this.actorId,
    required this.action,
    required this.entity,
    required this.entityRowId,
    required this.summary,
    this.beforeJson = '',
    this.afterJson = '',
    this.reason = '',
  });

  final String timestampIso;
  final int actorId;
  final TimeAuditAction action;
  final TimeAuditEntity entity;
  final int entityRowId;
  final String summary;
  final String beforeJson;
  final String afterJson;
  final String reason;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Timestamp': timestampIso,
      'Actor': [actorId],
      'Action': timeAuditActionLabel(action),
      'Entity': timeAuditEntityLabel(entity),
      'Entity Row ID': entityRowId,
      'Summary': summary,
      if (beforeJson.isNotEmpty) 'Before': beforeJson,
      if (afterJson.isNotEmpty) 'After': afterJson,
      if (reason.isNotEmpty) 'Reason': reason,
    };
  }
}
