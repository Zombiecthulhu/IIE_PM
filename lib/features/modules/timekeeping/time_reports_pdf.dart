import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/pdf_theme.dart';
import '../../../models/daily_time_sheet.dart';
import '../../../models/time_entry_line.dart';

/// Print-friendly PDF for one Daily Time Sheet (765) and its lines (766).
Future<pw.Document> buildDailyTimeSheetPdf({
  required DailyTimeSheet sheet,
  required List<TimeEntryLine> lines,
  required DateTime generatedAt,
}) async {
  final doc = pw.Document(theme: await pdfUnicodeTheme());
  final groups = _groupByEmployee(lines);

  final totalReg = lines.fold<num>(0, (a, l) => a + l.regularHours);
  final totalOt = lines.fold<num>(0, (a, l) => a + l.overtimeHours);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(28),
      build: (ctx) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            'Daily Time Sheet - ${_dateLabel(sheet.date)}',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Text(
          'Submitted by: ${sheet.foremanName}     Status: ${sheet.status}',
          style: const pw.TextStyle(fontSize: 11),
        ),
        pw.SizedBox(height: 10),
        if (lines.isEmpty)
          pw.Text('No time lines on this sheet.')
        else
          _buildGroupedTable(groups),
        pw.SizedBox(height: 10),
        pw.Text(
          'Totals - Regular: ${_num(totalReg)}     '
          'Overtime: ${_num(totalOt)}     '
          'Grand total: ${_num(totalReg + totalOt)}',
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 18),
        pw.Text(
          'Generated ${DateFormat.yMMMd().add_jm().format(generatedAt)}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );
  return doc;
}

/// Light tint used to separate alternating person blocks.
const _zebra = PdfColor.fromInt(0xFFEFF4FB);
/// Shading for absent rows so they stand out at a glance.
const _absentShade = PdfColor.fromInt(0xFFFCE8D5);

/// Groups lines by employee (one block per person), ordered by last name and
/// keeping each person's project lines together.
List<List<TimeEntryLine>> _groupByEmployee(List<TimeEntryLine> lines) {
  final byEmp = <int, List<TimeEntryLine>>{};
  for (final l in lines) {
    byEmp.putIfAbsent(l.employeeId, () => []).add(l);
  }
  final groups = byEmp.values.toList();
  for (final g in groups) {
    g.sort((a, b) =>
        a.projectNumber.toLowerCase().compareTo(b.projectNumber.toLowerCase()));
  }
  groups.sort((a, b) {
    final c = _lastName(a.first.employeeName)
        .compareTo(_lastName(b.first.employeeName));
    if (c != 0) return c;
    return a.first.employeeName
        .toLowerCase()
        .compareTo(b.first.employeeName.toLowerCase());
  });
  return groups;
}

String _lastName(String full) {
  final parts = full.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return full.toLowerCase();
  return parts.last.toLowerCase();
}

pw.Widget _buildGroupedTable(List<List<TimeEntryLine>> groups) {
  const widths = {
    0: pw.FlexColumnWidth(2.4),
    1: pw.FlexColumnWidth(1.6),
    2: pw.FlexColumnWidth(0.8),
    3: pw.FlexColumnWidth(0.8),
    4: pw.FlexColumnWidth(0.9),
    5: pw.FlexColumnWidth(2.9),
  };

  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey300),
      children: [
        _cell('Employee', bold: true),
        _cell('Project', bold: true),
        _cell('Reg', bold: true, align: pw.Alignment.centerRight),
        _cell('OT', bold: true, align: pw.Alignment.centerRight),
        _cell('Total', bold: true, align: pw.Alignment.centerRight),
        _cell('Notes', bold: true),
      ],
    ),
  ];

  for (var gi = 0; gi < groups.length; gi++) {
    final group = groups[gi];
    final blockBg = gi.isEven ? null : _zebra;
    final multi = group.length > 1;

    for (var i = 0; i < group.length; i++) {
      final l = group[i];
      final bg = l.isAbsent ? _absentShade : blockBg;
      final total = l.regularHours + l.overtimeHours;
      rows.add(
        pw.TableRow(
          decoration:
              bg == null ? null : pw.BoxDecoration(color: bg),
          children: [
            _cell(i == 0 ? l.employeeName : '', bold: i == 0),
            _cell(l.isAbsent ? 'Absent' : l.projectNumber,
                italic: l.isAbsent),
            _cell(l.isAbsent ? '' : _num(l.regularHours),
                align: pw.Alignment.centerRight),
            _cell(l.isAbsent ? '' : _num(l.overtimeHours),
                align: pw.Alignment.centerRight),
            _cell(l.isAbsent ? '' : _num(total),
                align: pw.Alignment.centerRight),
            _cell(l.notes),
          ],
        ),
      );
    }

    if (multi) {
      final reg = group.fold<num>(0, (a, l) => a + l.regularHours);
      final ot = group.fold<num>(0, (a, l) => a + l.overtimeHours);
      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: blockBg ?? PdfColors.grey100),
          children: [
            _cell('', ),
            _cell('Subtotal', bold: true),
            _cell(_num(reg), bold: true, align: pw.Alignment.centerRight),
            _cell(_num(ot), bold: true, align: pw.Alignment.centerRight),
            _cell(_num(reg + ot),
                bold: true, align: pw.Alignment.centerRight),
            _cell(''),
          ],
        ),
      );
    }
  }

  return pw.Table(
    columnWidths: widths,
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    children: rows,
  );
}

pw.Widget _cell(
  String text, {
  bool bold = false,
  bool italic = false,
  pw.Alignment align = pw.Alignment.centerLeft,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    child: pw.Align(
      alignment: align,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
        ),
      ),
    ),
  );
}

String _num(num v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toString();
}

String _dateLabel(String raw) {
  final ymd = raw.length >= 10 ? raw.substring(0, 10) : raw;
  final d = DateTime.tryParse(ymd);
  return d == null ? ymd : DateFormat.yMMMEd().format(d);
}
