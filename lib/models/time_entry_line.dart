import 'baserow_parsing.dart';

/// Row in Time Entry Lines (766) — one row per employee per project per day.
class TimeEntryLine {
  const TimeEntryLine({
    required this.id,
    required this.name,
    required this.dailyTimeSheetId,
    required this.employeeId,
    required this.employeeName,
    required this.projectId,
    required this.projectNumber,
    required this.regularHours,
    required this.overtimeHours,
    required this.totalHours,
    required this.notes,
    required this.date,
    required this.foreman,
    required this.isAbsent,
  });

  final int id;
  final String name;
  final int dailyTimeSheetId;
  final int employeeId;
  final String employeeName;
  final int projectId;
  final String projectNumber;
  final num regularHours;
  final num overtimeHours;
  final num totalHours;
  final String notes;
  final String date;
  final String foreman;
  final bool isAbsent;

  factory TimeEntryLine.fromJson(Map<String, dynamic> json) {
    // `Date` and `Foreman` are lookup fields — they come back as List of strings.
    final dateLookup = json['Date'];
    final foremanLookup = json['Foreman'];
    String firstLookup(Object? v) {
      if (v is List && v.isNotEmpty) {
        final first = v.first;
        if (first is Map && first['value'] != null) {
          return first['value'].toString();
        }
        return first.toString();
      }
      return asString(v);
    }

    return TimeEntryLine(
      id: asInt(json['id']),
      name: asString(json['Name']),
      dailyTimeSheetId: firstLinkId(json['Daily Time Sheet']),
      employeeId: firstLinkId(json['Employee']),
      employeeName: firstLinkValue(json['Employee']),
      projectId: firstLinkId(json['Project']),
      projectNumber: firstLinkValue(json['Project']),
      regularHours: asNum(json['Regular Hours']),
      overtimeHours: asNum(json['Overtime Hours']),
      totalHours: asNum(json['Total hours']),
      notes: asString(json['Notes']),
      date: firstLookup(dateLookup),
      foreman: firstLookup(foremanLookup),
      isAbsent: asBool(json['isAbsent']),
    );
  }
}

/// Payload for creating or updating Time Entry Lines (766).
class TimeEntryLineInput {
  const TimeEntryLineInput({
    required this.name,
    required this.dailyTimeSheetId,
    required this.employeeId,
    required this.projectId,
    this.regularHours = 0,
    this.overtimeHours = 0,
    this.notes = '',
    this.isAbsent = false,
  });

  final String name;
  final int dailyTimeSheetId;
  final int employeeId;
  final int projectId;
  final num regularHours;
  final num overtimeHours;
  final String notes;
  final bool isAbsent;

  Map<String, dynamic> toBaserowBody() => {
        'Name': name,
        'Daily Time Sheet': [dailyTimeSheetId],
        'Employee': [employeeId],
        'Project': [projectId],
        'Regular Hours': regularHours,
        'Overtime Hours': overtimeHours,
        if (notes.isNotEmpty) 'Notes': notes,
        'isAbsent': isAbsent,
      };
}
