import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/sign_ins_repository.dart';
import '../../../data/time_repository.dart';
import '../../project/widgets/data_card.dart';
import 'daily_time_sheet_tab.dart';
import 'time_verification.dart';
import 'field_sign_in_tab.dart';

/// Global Menu: sign-in, daily time sheets, office verification.
class TimekeepingPage extends StatelessWidget {
  const TimekeepingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Timekeeping'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Sign in', icon: Icon(Icons.how_to_reg_outlined)),
              Tab(
                  text: 'Daily time sheet',
                  icon: Icon(Icons.assignment_outlined)),
              Tab(
                  text: 'Verify / print',
                  icon: Icon(Icons.fact_check_outlined)),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            FieldSignInTab(),
            DailyTimeSheetTab(),
            _OfficeVerifyTab(),
          ],
        ),
      ),
    );
  }
}

class _OfficeVerifyTab extends ConsumerStatefulWidget {
  const _OfficeVerifyTab();

  @override
  ConsumerState<_OfficeVerifyTab> createState() => _OfficeVerifyTabState();
}

class _OfficeVerifyTabState extends ConsumerState<_OfficeVerifyTab> {
  DateTime _start = DateTime.now().subtract(const Duration(days: 7));
  DateTime _end = DateTime.now();
  List<TimeVerifyRow>? _rows;
  Object? _err;
  var _loading = false;

  String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final start = _fmt(_start);
      final end = _fmt(_end);
      final signIns =
          await ref.read(signInsRepositoryProvider).fetchBetween(start, end);
      final lines =
          await ref.read(timeRepositoryProvider).fetchBetweenDates(start, end);
      final rows = buildTimeVerifyRows(signIns: signIns, lines: lines);
      if (mounted) {
        setState(() {
          _rows = rows;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _exportCsv() async {
    final rows = _rows;
    if (rows == null || rows.isEmpty) return;
    final data = verifyRowsToCsvData(rows);
    final csvString = csv.encode(data);
    if (!mounted) return;
    await _showCsvDialog(context, csvString);
  }

  Future<void> _printPdf() async {
    final rows = _rows;
    if (rows == null || rows.isEmpty) return;
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              '${AppConstants.companyName} — Time verification '
              '${_fmt(_start)} … ${_fmt(_end)}',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Table.fromTextArray(
            headers: const [
              'Date',
              'Employee',
              'Sign-in',
              'Reg',
              'OT',
              'Status',
            ],
            data: [
              for (final r in rows)
                [
                  r.date,
                  r.employeeName,
                  r.signIn?.signedInAt ?? '—',
                  r.totalReg.toString(),
                  r.totalOt.toString(),
                  switch (r.status) {
                    TimeVerifyStatus.ok => 'OK',
                    TimeVerifyStatus.missingSignIn => 'No sign-in',
                    TimeVerifyStatus.missingHours => 'No hours',
                    TimeVerifyStatus.noActivity => '',
                  },
                ],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.grey300,
            ),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (f) async => doc.save());
  }

  Color _statusColor(TimeVerifyStatus s) {
    return switch (s) {
      TimeVerifyStatus.ok => Colors.green.shade800,
      TimeVerifyStatus.missingSignIn => Colors.red.shade800,
      TimeVerifyStatus.missingHours => Colors.orange.shade900,
      TimeVerifyStatus.noActivity => AppColors.textSecondary,
    };
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DataCard(
            title: 'Office verification',
            icon: Icons.analytics_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    FilledButton.tonal(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _start,
                          firstDate: DateTime(2020),
                          lastDate: _end,
                        );
                        if (d != null) setState(() => _start = d);
                      },
                      child: Text('Start ${_fmt(_start)}'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _end,
                          firstDate: _start,
                          lastDate: DateTime.now().add(const Duration(days: 7)),
                        );
                        if (d != null) setState(() => _end = d);
                      },
                      child: Text('End ${_fmt(_end)}'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _loading ? null : _load,
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Load'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          (_rows == null || _rows!.isEmpty) ? null : _exportCsv,
                      icon: const Icon(Icons.table_chart, size: 16),
                      label: const Text('Export CSV'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          (_rows == null || _rows!.isEmpty) ? null : _printPdf,
                      icon: const Icon(Icons.print, size: 16),
                      label: const Text('Print / PDF'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_err != null) ...[
            const SizedBox(height: 12),
            Text('$_err', style: TextStyle(color: Colors.red.shade800)),
          ],
          if (_rows != null) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Date')),
                  DataColumn(label: Text('Employee')),
                  DataColumn(label: Text('Sign-in')),
                  DataColumn(label: Text('Reg')),
                  DataColumn(label: Text('OT')),
                  DataColumn(label: Text('Status')),
                ],
                rows: [
                  for (final r in _rows!)
                    DataRow(
                      color: WidgetStateProperty.resolveWith((states) {
                        if (r.status != TimeVerifyStatus.ok) {
                          return Colors.orange.withValues(alpha: 0.12);
                        }
                        return null;
                      }),
                      cells: [
                        DataCell(Text(r.date)),
                        DataCell(Text(r.employeeName)),
                        DataCell(Text(r.signIn?.signedInAt ?? '—')),
                        DataCell(Text('${r.totalReg}')),
                        DataCell(Text('${r.totalOt}')),
                        DataCell(Text(
                          switch (r.status) {
                            TimeVerifyStatus.ok => 'OK',
                            TimeVerifyStatus.missingSignIn => 'Missing sign-in',
                            TimeVerifyStatus.missingHours =>
                              'Missing hours / lines',
                            TimeVerifyStatus.noActivity => '',
                          },
                          style: TextStyle(
                            color: _statusColor(r.status),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        )),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _showCsvDialog(BuildContext context, String csv) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('CSV ready'),
      content: SizedBox(
        width: 480,
        height: 240,
        child: SelectableText(csv, style: const TextStyle(fontSize: 11)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
