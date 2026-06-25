import 'dart:convert';

import '../../../models/field_sign_in.dart';
import '../../../models/time_audit_log.dart';

/// Builds concise before/after JSON for audit rows (changed keys only).
(String before, String after) auditDiffJson(
  Map<String, dynamic> before,
  Map<String, dynamic> after,
) {
  final changedBefore = <String, dynamic>{};
  final changedAfter = <String, dynamic>{};
  final keys = {...before.keys, ...after.keys};
  for (final k in keys) {
    final b = before[k];
    final a = after[k];
    if (b != a) {
      if (before.containsKey(k)) changedBefore[k] = b;
      if (after.containsKey(k)) changedAfter[k] = a;
    }
  }
  return (
    changedBefore.isEmpty ? '' : jsonEncode(changedBefore),
    changedAfter.isEmpty ? '' : jsonEncode(changedAfter),
  );
}

TimeAuditLogInput signInAuditInput({
  required int actorId,
  required TimeAuditAction action,
  required FieldSignIn row,
  Map<String, dynamic>? beforeSnapshot,
  String reason = '',
  String? summaryOverride,
}) {
  final after = row.auditSnapshot();
  final (beforeJson, afterJson) = beforeSnapshot == null
      ? ('', jsonEncode(after))
      : auditDiffJson(beforeSnapshot, after);
  final summary = summaryOverride ??
      switch (action) {
        TimeAuditAction.create => 'Sign-in created for ${row.employeeName}',
        TimeAuditAction.delete => 'Sign-in deleted for ${row.employeeName}',
        TimeAuditAction.correct =>
          'Sign-in corrected for ${row.employeeName}',
        TimeAuditAction.update =>
          'Sign-in updated for ${row.employeeName}',
      };
  return TimeAuditLogInput(
    timestampIso: DateTime.now().toUtc().toIso8601String(),
    actorId: actorId,
    action: action,
    entity: TimeAuditEntity.signIn,
    entityRowId: row.id,
    summary: summary,
    beforeJson: beforeJson,
    afterJson: afterJson,
    reason: reason,
  );
}

TimeAuditLogInput timeSheetAuditInput({
  required int actorId,
  required TimeAuditAction action,
  required int sheetId,
  required String summary,
  String beforeJson = '',
  String afterJson = '',
  String reason = '',
}) {
  return TimeAuditLogInput(
    timestampIso: DateTime.now().toUtc().toIso8601String(),
    actorId: actorId,
    action: action,
    entity: TimeAuditEntity.timeSheet,
    entityRowId: sheetId,
    summary: summary,
    beforeJson: beforeJson,
    afterJson: afterJson,
    reason: reason,
  );
}
