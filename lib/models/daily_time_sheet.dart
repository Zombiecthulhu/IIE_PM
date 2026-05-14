import 'baserow_parsing.dart';

/// Row in Daily Time Sheets (765).
class DailyTimeSheet {
  const DailyTimeSheet({
    required this.id,
    required this.date,
    required this.foremanId,
    required this.foremanName,
    required this.status,
    required this.notes,
  });

  final int id;
  final String date;
  final int foremanId;
  final String foremanName;
  final String status;
  final String notes;

  factory DailyTimeSheet.fromJson(Map<String, dynamic> json) {
    return DailyTimeSheet(
      id: asInt(json['id']),
      date: asString(json['Date']),
      foremanId: firstLinkId(json['Foreman']),
      foremanName: firstLinkValue(json['Foreman']),
      status: asString(json['Status']),
      notes: asString(json['Notes']),
    );
  }
}

class DailyTimeSheetInput {
  const DailyTimeSheetInput({
    required this.date,
    required this.foremanId,
    this.status = 'Draft',
    this.notes = '',
  });

  final String date;
  final int foremanId;
  final String status;
  final String notes;

  Map<String, dynamic> toBaserowBody() => {
        'Date': date,
        'Foreman': [foremanId],
        'Status': status,
        if (notes.isNotEmpty) 'Notes': notes,
      };
}
