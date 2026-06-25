import 'dart:convert';

import '../../../core/constants.dart';
import '../../../models/employee.dart';
import '../../../models/time_attestation_question.dart';

/// Encode attestation checkbox answers for Baserow long_text JSON fields.
String encodeAttestations(Map<int, bool> answers) {
  if (answers.isEmpty) return '';
  final encoded = <String, bool>{};
  for (final e in answers.entries) {
    encoded['${e.key}'] = e.value;
  }
  return jsonEncode(encoded);
}

Map<int, bool> decodeAttestations(String raw) {
  if (raw.trim().isEmpty) return {};
  try {
    final parsed = jsonDecode(raw);
    if (parsed is! Map) return {};
    final out = <int, bool>{};
    for (final e in parsed.entries) {
      final id = int.tryParse('${e.key}');
      if (id == null) continue;
      out[id] = e.value == true;
    }
    return out;
  } catch (_) {
    return {};
  }
}

bool attestationsPassRequired(
  List<TimeAttestationQuestion> questions,
  Map<int, bool> answers,
) {
  for (final q in questions) {
    if (!q.required) continue;
    if (answers[q.id] != true) return false;
  }
  return true;
}

/// Match a 4-digit PIN to an active employee. Returns null if no match.
Employee? employeeForTimeClockPin(String pin, List<Employee> employees) {
  final normalized = pin.trim();
  if (normalized.length != 4) return null;
  for (final e in employees) {
    if (!e.active) continue;
    if (e.timeClockPin == normalized) return e;
  }
  return null;
}

/// Whether [pin] matches this employee's kiosk PIN.
bool employeePinMatches(Employee employee, String pin) {
  if (!employee.active) return false;
  final normalized = pin.trim();
  return normalized.length == 4 && employee.timeClockPin == normalized;
}

/// Foreman / office PIN for kiosk enter & exit. Prefers [preferredActorId] when set.
Employee? foremanForTimeClockPin(
  String pin,
  List<Employee> employees, {
  int? preferredActorId,
}) {
  final normalized = pin.trim();
  if (normalized.length != 4) return null;

  if (preferredActorId != null) {
    for (final e in employees) {
      if (e.id != preferredActorId || !e.active) continue;
      if (!canManageTimekeeping(e.role)) continue;
      if (e.timeClockPin == normalized) return e;
    }
  }

  for (final e in employees) {
    if (!e.active || !canManageTimekeeping(e.role)) continue;
    if (e.timeClockPin == normalized) return e;
  }
  return null;
}

bool isTimekeepingForemanRole(String role) =>
    AppConstants.isDailyTimeSheetForemanRole(role);

bool canManageTimekeeping(String role) => isTimekeepingForemanRole(role);

bool canViewPayrollReports(String role) {
  const officePm = {'Office Admin', 'Project Manager'};
  return officePm.contains(role.trim());
}
