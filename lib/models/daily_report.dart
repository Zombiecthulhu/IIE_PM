import '../features/project/widgets/file_thumbnail.dart';
import 'baserow_parsing.dart';

/// Row in Daily Reports (756) — what a foreman submits at end of day.
class DailyReport {
  const DailyReport({
    required this.id,
    required this.date,
    required this.projectId,
    required this.weather,
    required this.temperature,
    required this.workPerformed,
    required this.equipmentUsed,
    required this.materialDelivered,
    required this.manpower,
    required this.crew,
    required this.visitors,
    required this.safetyIncidents,
    required this.delays,
    required this.workHours,
    required this.percentComplete,
    required this.submittedBy,
    required this.notes,
    required this.createdOn,
    required this.photos,
  });

  final int id;
  final String date;
  final int projectId;
  final String weather;
  final String temperature;
  final String workPerformed;
  final String equipmentUsed;
  final String materialDelivered;
  final num manpower;
  final List<String> crew;
  final String visitors;
  final String safetyIncidents;
  final String delays;
  final String workHours;
  final num percentComplete;
  final String submittedBy;
  final String notes;
  final String createdOn;
  final List<FileEntry> photos;

  factory DailyReport.fromJson(Map<String, dynamic> json) {
    return DailyReport(
      id: asInt(json['id']),
      date: asString(json['Date']),
      projectId: firstLinkId(json['Project']),
      weather: asString(json['Weather']),
      temperature: asString(json['Temperature']),
      workPerformed: asString(json['Work Performed']),
      equipmentUsed: asString(json['Equipment Used']),
      materialDelivered: asString(json['Material Delivered']),
      manpower: asNum(json['Manpower']),
      crew: linkValues(json['Crew']),
      visitors: asString(json['Visitors']),
      safetyIncidents: asString(json['Safety Incidents']),
      delays: asString(json['Delays/Issues']),
      workHours: asString(json['Work Hours']),
      percentComplete: asNum(json['Percent Complete']),
      submittedBy: firstLinkValue(json['Submitted By']),
      notes: asString(json['Notes']),
      createdOn: asString(json['Created on']),
      photos: parseFileField(json['Photos']),
    );
  }
}
