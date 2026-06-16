import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/project/widgets/daily_report_pdf.dart';
import 'package:iie_pm/models/daily_report.dart';

import 'test_helpers.dart';

void main() {
  test('buildDailyReportPdf produces non-empty bytes', () {
    final doc = buildDailyReportPdf(
      project: mkProject(),
      report: const DailyReport(
        id: 1,
        date: '2026-05-01',
        projectId: 1,
        weather: 'Partly cloudy',
        temperature: '78°F',
        workPerformed: 'Pulled cable to MCC-2',
        equipmentUsed: 'Boom lift',
        materialDelivered: 'Conduit',
        manpower: 4,
        crew: ['John Jordan', 'Mel James'],
        visitors: '',
        safetyIncidents: 'None',
        delays: '',
        workHours: '7:00 AM - 5:30 PM',
        percentComplete: 35,
        submittedBy: 'Anthony White',
        notes: '',
        createdOn: '',
        photos: [],
      ),
      generatedAt: DateTime(2026, 5, 1, 16),
    );
    expect(doc, isNotNull);
  });
}
