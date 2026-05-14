import 'baserow_parsing.dart';

/// Row in Calendar Events (782).
class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.endDate,
    required this.time,
    required this.eventType,
    required this.projectId,
    required this.description,
    required this.createdBy,
  });

  final int id;
  final String title;
  final String date;
  final String endDate;
  final String time;
  final String eventType;
  final int projectId;
  final String description;
  final String createdBy;

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    return CalendarEvent(
      id: asInt(json['id']),
      title: asString(json['Title']),
      date: asString(json['Date']),
      endDate: asString(json['End Date']),
      time: asString(json['Time']),
      eventType: asString(json['Event Type']),
      projectId: firstLinkId(json['Project']),
      description: asString(json['Description']),
      createdBy: firstLinkValue(json['Created By']),
    );
  }
}
