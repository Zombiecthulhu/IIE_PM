import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/daily_report.dart';
import 'baserow_client.dart';

final dailyReportsRepositoryProvider = Provider<DailyReportsRepository>(
  (ref) => DailyReportsRepository(ref.watch(baserowClientProvider)),
);

/// All editable fields for creating a Daily Report row in Baserow (756).
class DailyReportInput {
  const DailyReportInput({
    required this.projectId,
    required this.date,
    this.weather = '',
    this.temperature = '',
    this.workPerformed = '',
    this.equipmentUsed = '',
    this.materialDelivered = '',
    this.manpower = 0,
    this.crewIds = const [],
    this.visitors = '',
    this.safetyIncidents = '',
    this.delays = '',
    this.workHours = '',
    this.percentComplete = 0,
    this.submittedById,
    this.notes = '',
    this.photos = const [],
  });

  final int projectId;
  final String date; // ISO yyyy-mm-dd
  final String weather;
  final String temperature;
  final String workPerformed;
  final String equipmentUsed;
  final String materialDelivered;
  final num manpower;
  final List<int> crewIds;
  final String visitors;
  final String safetyIncidents;
  final String delays;
  final String workHours;
  final num percentComplete;
  final int? submittedById;
  final String notes;

  /// Photo descriptors that have already been uploaded via
  /// [BaserowClient.uploadUserFile]. They will be attached to the Daily Report's
  /// `Photos` file field on create.
  final List<UploadedFile> photos;

  /// Baserow body, keyed by user field names.
  Map<String, dynamic> toBaserowBody() {
    return {
      'Date': date,
      'Project': [projectId],
      if (weather.isNotEmpty) 'Weather': weather,
      if (temperature.isNotEmpty) 'Temperature': temperature,
      if (workPerformed.isNotEmpty) 'Work Performed': workPerformed,
      if (equipmentUsed.isNotEmpty) 'Equipment Used': equipmentUsed,
      if (materialDelivered.isNotEmpty)
        'Material Delivered': materialDelivered,
      'Manpower': manpower,
      if (crewIds.isNotEmpty) 'Crew': crewIds,
      if (visitors.isNotEmpty) 'Visitors': visitors,
      if (safetyIncidents.isNotEmpty) 'Safety Incidents': safetyIncidents,
      if (delays.isNotEmpty) 'Delays/Issues': delays,
      if (workHours.isNotEmpty) 'Work Hours': workHours,
      'Percent Complete': percentComplete,
      if (submittedById != null) 'Submitted By': [submittedById],
      if (notes.isNotEmpty) 'Notes': notes,
      if (photos.isNotEmpty)
        'Photos': photos.map((f) => f.toFileFieldEntry()).toList(),
    };
  }
}

class DailyReportsRepository {
  DailyReportsRepository(this._client);
  final BaserowClient _client;

  Future<List<DailyReport>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.dailyReportsTableId),
      query: {
        'filter__Project__link_row_has': '$projectId',
        'order_by': '-Date',
      },
    );
    return rows.map(DailyReport.fromJson).toList();
  }

  Future<List<DailyReport>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.dailyReportsTableId),
      query: {'order_by': '-Date', 'size': 200},
    );
    return rows.map(DailyReport.fromJson).toList();
  }

  /// Create a new row and return the created [DailyReport]. Throws on Baserow
  /// validation errors (Dio surfaces them as DioException).
  Future<DailyReport> create(DailyReportInput input) async {
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.dailyReportsTableId),
      input.toBaserowBody(),
    );
    return DailyReport.fromJson(created);
  }
}
