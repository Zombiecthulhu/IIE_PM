import 'baserow_parsing.dart';

enum ChangeOrderAuditAction { create, update, statusChange, delete }

ChangeOrderAuditAction changeOrderAuditActionFromString(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'update':
      return ChangeOrderAuditAction.update;
    case 'status change':
      return ChangeOrderAuditAction.statusChange;
    case 'delete':
      return ChangeOrderAuditAction.delete;
    default:
      return ChangeOrderAuditAction.create;
  }
}

String changeOrderAuditActionLabel(ChangeOrderAuditAction a) {
  switch (a) {
    case ChangeOrderAuditAction.create:
      return 'Create';
    case ChangeOrderAuditAction.update:
      return 'Update';
    case ChangeOrderAuditAction.statusChange:
      return 'Status Change';
    case ChangeOrderAuditAction.delete:
      return 'Delete';
  }
}

/// Row in Change Order Audit Log (795).
class ChangeOrderAuditEntry {
  const ChangeOrderAuditEntry({
    required this.id,
    required this.timestamp,
    required this.actorId,
    required this.actorName,
    required this.action,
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
  final ChangeOrderAuditAction action;
  final int entityRowId;
  final String summary;
  final String beforeJson;
  final String afterJson;
  final String reason;

  factory ChangeOrderAuditEntry.fromJson(Map<String, dynamic> json) {
    return ChangeOrderAuditEntry(
      id: asInt(json['id']),
      timestamp: asString(json['Timestamp']),
      actorId: firstLinkId(json['Actor']),
      actorName: firstLinkValue(json['Actor']),
      action: changeOrderAuditActionFromString(asString(json['Action'])),
      entityRowId: asInt(json['Entity Row ID']),
      summary: asString(json['Summary']),
      beforeJson: asString(json['Before']),
      afterJson: asString(json['After']),
      reason: asString(json['Reason']),
    );
  }
}

class ChangeOrderAuditInput {
  const ChangeOrderAuditInput({
    required this.timestampIso,
    required this.action,
    required this.entityRowId,
    required this.summary,
    this.actorId,
    this.beforeJson = '',
    this.afterJson = '',
    this.reason = '',
  });

  final String timestampIso;
  final ChangeOrderAuditAction action;
  final int entityRowId;
  final String summary;
  final int? actorId;
  final String beforeJson;
  final String afterJson;
  final String reason;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Timestamp': timestampIso,
      if (actorId != null) 'Actor': [actorId],
      'Action': changeOrderAuditActionLabel(action),
      'Entity Row ID': entityRowId,
      'Summary': summary,
      if (beforeJson.isNotEmpty) 'Before': beforeJson,
      if (afterJson.isNotEmpty) 'After': afterJson,
      if (reason.isNotEmpty) 'Reason': reason,
    };
  }
}
