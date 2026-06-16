import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/constants.dart';
import '../../../models/project.dart';
import '../../../models/toolbox_talk.dart';
import '../../../models/toolbox_talk_topic.dart';
import '../../../models/toolbox_talk_topic_content.dart';

pw.Document buildToolboxTalkPdf({
  required Project project,
  required ToolboxTalk talk,
  required ToolboxTalkTopic? topic,
  required DateTime generatedAt,
}) {
  final doc = pw.Document();
  final dateLabel = _prettyDate(talk.date);
  final topicTitle =
      talk.topicTitle.isNotEmpty ? talk.topicTitle : 'Toolbox Talk';
  final overview = topic?.presenterOverview ?? '';
  final keyPoints = topic?.presenterKeyPoints ?? const <String>[];
  final questions = topic?.presenterDiscussionQuestions ?? const <String>[];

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
                      'Toolbox Talk — Attendance',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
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
        if (talk.location.isNotEmpty) _infoRow('Location', talk.location),
        if (talk.presentedBy.isNotEmpty)
          _infoRow('Presented by', talk.presentedBy),
        pw.SizedBox(height: 10),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Topic',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                topicTitle,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (overview.isNotEmpty) ...[
                pw.SizedBox(height: 6),
                pw.Text(overview, style: const pw.TextStyle(fontSize: 10)),
              ],
            ],
          ),
        ),
        if (keyPoints.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text(
            'Key points covered',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          for (var i = 0; i < keyPoints.length; i++)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text(
                '${i + 1}. ${keyPoints[i]}',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
            ),
        ],
        if (questions.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text(
            'Discussion',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          for (final q in questions)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text('? $q', style: const pw.TextStyle(fontSize: 9.5)),
            ),
        ],
        if (talk.notes.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          _infoRow('Notes', talk.notes),
        ],
        pw.SizedBox(height: 14),
        pw.Text(
          'Attendance (${talk.attendees.length})',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (talk.attendees.isEmpty)
          pw.Text(
            'No attendees recorded.',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(28),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  _cell('#', bold: true, center: true),
                  _cell('Name', bold: true),
                  _cell('Signature', bold: true),
                ],
              ),
              for (var i = 0; i < talk.attendees.length; i++)
                pw.TableRow(
                  children: [
                    _cell('${i + 1}', center: true),
                    _cell(talk.attendees[i]),
                    _cell(''),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 20),
        pw.Divider(color: PdfColors.grey400, height: 0.5),
        pw.SizedBox(height: 4),
        pw.Text(
          'Generated ${DateFormat('MMM d, yyyy h:mm a').format(generatedAt)}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );

  return doc;
}

Future<void> printToolboxTalkPdf({
  required Project project,
  required ToolboxTalk talk,
  ToolboxTalkTopic? topic,
}) async {
  final doc = buildToolboxTalkPdf(
    project: project,
    talk: talk,
    topic: topic,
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
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ),
      ],
    ),
  );
}

pw.Widget _cell(String text, {bool bold = false, bool center = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    child: pw.Text(
      text,
      textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
      style: pw.TextStyle(
        fontSize: 9.5,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

String _prettyDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso.isEmpty ? '—' : iso;
  return DateFormat('EEEE, MMM d, yyyy').format(d);
}
