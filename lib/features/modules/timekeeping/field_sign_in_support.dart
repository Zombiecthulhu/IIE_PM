import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/baserow_datetime.dart';
import '../../../data/sign_ins_repository.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';

final signInsForDateProvider =
    FutureProvider.autoDispose.family<List<FieldSignIn>, String>((ref, ymd) {
  return ref.watch(signInsRepositoryProvider).fetchForWorkDate(ymd);
});

/// Section order for field sign-in list (matches kiosk grouping).
const signInRoleSectionOrder = [
  'Office Admin',
  'Project Manager',
  'Foreman',
  'Journeyman',
  'Apprentice',
  'Construction Worker',
];

String signInSectionForRole(String role) {
  final t = role.trim();
  if (t.isEmpty) return 'Other';
  if (signInRoleSectionOrder.contains(t)) return t;
  return 'Other';
}

int signInRoleRank(String role) {
  final section = signInSectionForRole(role);
  if (section == 'Other') return signInRoleSectionOrder.length;
  final i = signInRoleSectionOrder.indexOf(section);
  return i >= 0 ? i : signInRoleSectionOrder.length;
}

/// Last name used for sorting; falls back to the last token of the full name.
String effectiveLastName(Employee e) {
  final l = e.lastName.trim();
  if (l.isNotEmpty) return l;
  return lastNameFromFullName(e.name);
}

/// Best-effort last name from a "First Last" style string.
String lastNameFromFullName(String full) {
  final parts = full.trim().split(RegExp(r'\s+'));
  return parts.isEmpty ? full.trim() : parts.last;
}

/// Pure alphabetical by last name, then first name (the time-system default).
int compareEmployeesByLastName(Employee a, Employee b) {
  final c =
      effectiveLastName(a).toLowerCase().compareTo(effectiveLastName(b).toLowerCase());
  if (c != 0) return c;
  return a.firstName.toLowerCase().compareTo(b.firstName.toLowerCase());
}

/// Classification first (see [signInRoleSectionOrder]), then last name, first name.
int compareEmployeesSignInSort(Employee a, Employee b) {
  final r = signInRoleRank(a.role).compareTo(signInRoleRank(b.role));
  if (r != 0) return r;
  final la = a.lastName.toLowerCase();
  final lb = b.lastName.toLowerCase();
  final c = la.compareTo(lb);
  if (c != 0) return c;
  return a.firstName.toLowerCase().compareTo(b.firstName.toLowerCase());
}

/// Alphabetical by last name, then first name; then sign-in time when the same
/// employee has multiple rows.
int compareFieldSignInsSheetOrder(
  FieldSignIn a,
  FieldSignIn b,
  Map<int, Employee> employeeById,
) {
  final ea = employeeById[a.employeeId];
  final eb = employeeById[b.employeeId];
  if (ea != null && eb != null) {
    final c = compareEmployeesByLastName(ea, eb);
    if (c != 0) return c;
  } else {
    final la = (ea != null ? effectiveLastName(ea) : lastNameFromFullName(a.employeeName))
        .toLowerCase();
    final lb = (eb != null ? effectiveLastName(eb) : lastNameFromFullName(b.employeeName))
        .toLowerCase();
    final byLast = la.compareTo(lb);
    if (byLast != 0) return byLast;
  }
  return a.signedInAt.compareTo(b.signedInAt);
}

/// Sign-in sheet / PDF row order (classification + last name).
List<FieldSignIn> sortedSignInsForSheet(
  List<FieldSignIn> all,
  Map<int, Employee> employeeById,
) {
  final list = all.toList()
    ..sort((a, b) => compareFieldSignInsSheetOrder(a, b, employeeById));
  return list;
}

class SignInUiRow {
  const SignInUiRow.header(String title)
      : sectionTitle = title,
        employee = null;
  SignInUiRow.item(Employee e)
      : sectionTitle = null,
        employee = e;

  final String? sectionTitle;
  final Employee? employee;

  bool get isHeader => sectionTitle != null;
}

/// Inserts a header row whenever the role section changes.
List<SignInUiRow> buildSignInSectionedRows(List<Employee> employees) {
  if (employees.isEmpty) return [];
  final sorted = List<Employee>.from(employees)..sort(compareEmployeesSignInSort);
  final out = <SignInUiRow>[];
  String? lastSection;
  for (final e in sorted) {
    final sec = signInSectionForRole(e.role);
    if (sec != lastSection) {
      lastSection = sec;
      out.add(SignInUiRow.header(sec));
    }
    out.add(SignInUiRow.item(e));
  }
  return out;
}

Map<int, FieldSignIn> activeSignInByEmployee(List<FieldSignIn> list) {
  final open = list.where((s) => s.signedOutAt.trim().isEmpty);
  final map = <int, FieldSignIn>{};
  for (final s in open) {
    final cur = map[s.employeeId];
    if (cur == null || s.id > cur.id) map[s.employeeId] = s;
  }
  return map;
}

String signInSectionBannerTitle(String section) {
  return switch (section) {
    'Journeyman' => 'Journeyman (JW)',
    _ => section,
  };
}

String formatSignInHoursWorked(FieldSignIn s, DateTime now) {
  final start = parseBaserowStoredDateTime(s.signedInAt);
  if (start == null) return '—';
  final endStr = s.signedOutAt.trim();
  final end =
      endStr.isEmpty ? now : parseBaserowStoredDateTime(endStr) ?? now;
  final d = end.difference(start);
  if (d.isNegative) return '—';
  final h = d.inMinutes / 60.0;
  return '${h.toStringAsFixed(2)} h';
}

/// Same as [formatSignInHoursWorked] but uses [parseBaserowSheetDisplayTime] so
/// hours match **sign-in sheet** clock labels when API returns local wall times.
String formatSignInHoursWorkedForSheet(FieldSignIn s, DateTime now) {
  final start = parseBaserowSheetDisplayTime(s.signedInAt);
  if (start == null) return '—';
  final endStr = s.signedOutAt.trim();
  final end =
      endStr.isEmpty ? now : parseBaserowSheetDisplayTime(endStr) ?? now;
  final d = end.difference(start);
  if (d.isNegative) return '—';
  final h = d.inMinutes / 60.0;
  return '${h.toStringAsFixed(2)} h';
}
