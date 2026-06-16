import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/constants.dart';
import '../../../models/daily_report.dart';
import '../../../models/project.dart';

/// Builds a printable daily field report PDF.
pw.Document buildDailyReportPdf({
  required Project project,
  required DailyReport report,
  required DateTime generatedAt,
}) {
  final doc = pw.Document();
  final dateLabel = _prettyDate(report.date);

  doc.addPage(
    pw.MultiPage(
      pageTheme: const pw.PageTheme(
        margin: pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      ),
      build: (context) => [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromInt(0xFF1B2A4A),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AppConstants.companyName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Daily Field Report',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    dateLabel,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    project.projectNumber.isEmpty ? '—' : project.projectNumber,
                    style: const pw.TextStyle(
                      color: PdfColors.grey300,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        _infoRow('Project', project.name.isEmpty ? '—' : project.name),
        _infoRow('Client', project.clientDisplay),
        _infoRow('Location', project.locationDisplay),
        if (report.submittedBy.isNotEmpty)
          _infoRow('Submitted by', report.submittedBy),
        pw.SizedBox(height: 10),
        pw.Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (report.weather.isNotEmpty || report.temperature.isNotEmpty)
              _chip(
                'Weather',
                [report.weather, report.temperature]
                    .where((s) => s.isNotEmpty)
                    .join(' · '),
              ),
            _chip('Manpower', '${report.manpower}'),
            _chip('% Complete', '${report.percentComplete}%'),
            if (report.workHours.isNotEmpty)
              _chip('Work hours', report.workHours),
            if (report.photos.isNotEmpty)
              _chip('Photos', '${report.photos.length} attached'),
          ],
        ),
        pw.SizedBox(height: 14),
        if (report.workPerformed.isNotEmpty) ...[
          _sectionTitle('Work Performed'),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              report.workPerformed,
              style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 1.35),
            ),
          ),
          pw.SizedBox(height: 12),
        ],
        if (report.equipmentUsed.isNotEmpty)
          _textSection('Equipment Used', report.equipmentUsed),
        if (report.materialDelivered.isNotEmpty)
          _textSection('Material Delivered', report.materialDelivered),
        if (report.crew.isNotEmpty)
          _textSection('Crew on Site', report.crew.join(', ')),
        if (report.visitors.isNotEmpty)
          _textSection('Visitors', report.visitors),
        if (report.safetyIncidents.isNotEmpty)
          _textSection('Safety Incidents', report.safetyIncidents),
        if (report.delays.isNotEmpty)
          _textSection('Delays / Issues', report.delays),
        if (report.notes.isNotEmpty) _textSection('Notes', report.notes),
        pw.SizedBox(height: 18),
        pw.Divider(color: PdfColors.grey400, height: 0.5),
        pw.SizedBox(height: 6),
        pw.Text(
          'Generated ${DateFormat.yMMMd().add_jm().format(generatedAt)}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );
  return doc;
}

Future<void> printDailyReportPdf({
  required Project project,
  required DailyReport report,
}) async {
  final doc = buildDailyReportPdf(
    project: project,
    report: report,
    generatedAt: DateTime.now(),
  );
  await Printing.layoutPdf(onLayout: (format) async => doc.save());
}

pw.Widget _infoRow(String label, String value) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 4),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 88,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ),
      ],
    ),
  );
}

pw.Widget _chip(String label, String value) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: pw.BoxDecoration(
      color: PdfColors.grey200,
      borderRadius: pw.BorderRadius.circular(4),
      border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label.toUpperCase(),
          style: pw.TextStyle(
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey700,
            letterSpacing: 0.4,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
}

pw.Widget _sectionTitle(String title) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Text(
      title.toUpperCase(),
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        letterSpacing: 0.5,
        color: PdfColors.grey800,
      ),
    ),
  );
}

pw.Widget _textSection(String title, String body) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 10),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle(title),
        pw.Text(body, style: const pw.TextStyle(fontSize: 10, lineSpacing: 1.3)),
      ],
    ),
  );
}

String _prettyDate(String iso) {
  if (iso.length < 10) return iso.isEmpty ? '—' : iso;
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  return DateFormat.yMMMEd().format(dt);
}
