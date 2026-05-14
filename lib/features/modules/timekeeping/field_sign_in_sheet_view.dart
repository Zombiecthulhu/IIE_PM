import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/baserow_datetime.dart';
import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/sign_ins_repository.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';
import 'field_sign_in_support.dart';

String _fmtTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '—';
  final d = parseBaserowSheetDisplayTime(iso.trim());
  if (d == null) return iso.trim();
  return DateFormat.jm().format(d.toLocal());
}

/// Full-day sheet (all sign-ins for the work date) for print/PDF.
pw.Document buildFieldSignInDayPdf({
  required String workDateYmd,
  required String workDateFormatted,
  required List<FieldSignIn> allForDay,
  required Map<int, Employee> employeeById,
  required DateTime generatedAt,
}) {
  final rowData = allForDay.map((s) {
    final emp = employeeById[s.employeeId];
    final role = emp?.role.trim().isNotEmpty == true ? emp!.role : '—';
    final inStr = _fmtTime(s.signedInAt);
    final outRaw = s.signedOutAt.trim();
    final outStr = outRaw.isEmpty ? '—' : _fmtTime(outRaw);
    final hrs = formatSignInHoursWorkedForSheet(s, generatedAt);
    final noteTxt = s.notes.trim();
    final noteShort = noteTxt.isEmpty
        ? '—'
        : (noteTxt.length > 80 ? '${noteTxt.substring(0, 77)}…' : noteTxt);
    pw.Widget sigCell;
    final raw = s.signature.trim();
    if (raw.isEmpty) {
      sigCell = pw.Text('—', style: const pw.TextStyle(fontSize: 8));
    } else {
      try {
        final bytes = base64Decode(raw);
        sigCell = pw.Image(
          pw.MemoryImage(bytes),
          width: 64,
          height: 28,
          fit: pw.BoxFit.contain,
        );
      } catch (_) {
        sigCell = pw.Text('—', style: const pw.TextStyle(fontSize: 8));
      }
    }
    return (
      name: s.employeeName,
      role: role,
      inStr: inStr,
      outStr: outStr,
      hrs: hrs,
      note: noteShort,
      sig: sigCell,
    );
  }).toList();

  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      build: (ctx) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            '${AppConstants.companyName} — Field sign-in sheet',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Text(
          'Work date: $workDateFormatted ($workDateYmd)',
          style: pw.TextStyle(fontSize: 11),
        ),
        pw.Text(
          'Printed: ${DateFormat.yMMMd().add_jm().format(generatedAt)}',
          style: const pw.TextStyle(fontSize: 9),
        ),
        pw.SizedBox(height: 12),
        if (rowData.isEmpty)
          pw.Text(
            'No sign-ins for this work date.',
            style: const pw.TextStyle(fontSize: 10),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.8),
              1: const pw.FlexColumnWidth(1.1),
              2: const pw.FlexColumnWidth(0.85),
              3: const pw.FlexColumnWidth(0.85),
              4: const pw.FlexColumnWidth(0.7),
              5: const pw.FlexColumnWidth(1.5),
              6: const pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                decoration:
                    const pw.BoxDecoration(color: PdfColors.grey300),
                children: [
                  _pdfHdr('Employee'),
                  _pdfHdr('Role'),
                  _pdfHdr('In'),
                  _pdfHdr('Out'),
                  _pdfHdr('Hrs'),
                  _pdfHdr('Notes'),
                  _pdfHdr('Sig'),
                ],
              ),
              for (final r in rowData)
                pw.TableRow(
                  verticalAlignment: pw.TableCellVerticalAlignment.middle,
                  children: [
                    _pdfCell(r.name),
                    _pdfCell(r.role),
                    _pdfCell(r.inStr),
                    _pdfCell(r.outStr),
                    _pdfCell(r.hrs),
                    _pdfCell(r.note),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: r.sig,
                    ),
                  ],
                ),
            ],
          ),
      ],
    ),
  );
  return doc;
}

pw.Widget _pdfHdr(String t) => pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        t,
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
      ),
    );

pw.Widget _pdfCell(String t) => pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(t, style: const pw.TextStyle(fontSize: 8)),
    );

Widget _signaturePreview(String raw) {
  final t = raw.trim();
  if (t.isEmpty) {
    return Text(
      'No signature',
      style: TextStyle(
        fontSize: 12,
        color: Colors.grey.shade600,
        fontStyle: FontStyle.italic,
      ),
    );
  }
  try {
    final bytes = base64Decode(t);
    if (bytes.isEmpty) {
      return const Text('—', style: TextStyle(color: AppColors.textSecondary));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        color: Colors.white,
        constraints: const BoxConstraints(maxHeight: 72, maxWidth: 200),
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
        ),
      ),
    );
  } catch (_) {
    return const Text(
      '(invalid signature data)',
      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
    );
  }
}

Future<void> showFieldSignInSheetViewer(
  BuildContext context, {
  required String workDateYmd,
  required DateTime workDate,
  required List<FieldSignIn> allForDay,
  required List<Employee> allEmployees,
}) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _SignInSheetDialog(
      workDateYmd: workDateYmd,
      workDate: workDate,
      initialRows: allForDay,
      allEmployees: allEmployees,
    ),
  );
}

class _SignInSheetDialog extends ConsumerStatefulWidget {
  const _SignInSheetDialog({
    required this.workDateYmd,
    required this.workDate,
    required this.initialRows,
    required this.allEmployees,
  });

  final String workDateYmd;
  final DateTime workDate;
  final List<FieldSignIn> initialRows;
  final List<Employee> allEmployees;

  @override
  ConsumerState<_SignInSheetDialog> createState() => _SignInSheetDialogState();
}

class _SignInSheetDialogState extends ConsumerState<_SignInSheetDialog> {
  late Map<int, Employee> _byId;
  late List<FieldSignIn> _rows;
  var _busyId = 0;

  @override
  void initState() {
    super.initState();
    _byId = {for (final e in widget.allEmployees) e.id: e};
    _rows = sortedSignInsForSheet(
      List<FieldSignIn>.from(widget.initialRows),
      _byId,
    );
  }

  int get _onSiteCount =>
      _rows.where((s) => s.signedOutAt.trim().isEmpty).length;

  void _patchRow(FieldSignIn updated) {
    setState(() {
      final i = _rows.indexWhere((e) => e.id == updated.id);
      if (i >= 0) _rows[i] = updated;
      _rows = sortedSignInsForSheet(_rows, _byId);
    });
  }

  Future<void> _editNotes(FieldSignIn s) async {
    final controller = TextEditingController(text: s.notes);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Notes — ${s.employeeName}'),
        content: TextField(
          controller: controller,
          maxLines: 5,
          autofocus: true,
          decoration: const InputDecoration(
            hintText:
                'Explain exceptions, corrections, late arrivals, etc.',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final text = controller.text.trim();
    controller.dispose();
    if (ok != true || !mounted) return;

    setState(() => _busyId = s.id);
    try {
      final updated = await ref.read(signInsRepositoryProvider).updateNotes(
            rowId: s.id,
            notes: text,
          );
      if (!mounted) return;
      _patchRow(updated);
      ref.invalidate(signInsForDateProvider(widget.workDateYmd));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save notes: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateFmt = DateFormat.yMMMEd().format(widget.workDate);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SizedBox(
        width: 640,
        height: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: AppColors.navy,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sign-in sheet',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            dateFmt,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${widget.workDateYmd} · ${_rows.length} entr${_rows.length == 1 ? 'y' : 'ies'} · $_onSiteCount on site',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _rows.isEmpty
                          ? null
                          : () async {
                              final doc = buildFieldSignInDayPdf(
                                workDateYmd: widget.workDateYmd,
                                workDateFormatted: dateFmt,
                                allForDay: _rows,
                                employeeById: _byId,
                                generatedAt: DateTime.now(),
                              );
                              await Printing.layoutPdf(
                                onLayout: (f) async => doc.save(),
                              );
                            },
                      icon: const Icon(Icons.print_outlined,
                          color: Colors.white),
                      tooltip: 'Print',
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _rows.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No sign-ins for this work date.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 12,
                      ),
                      itemCount: _rows.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1, color: AppColors.divider),
                      itemBuilder: (c, i) {
                        final s = _rows[i];
                        final emp = _byId[s.employeeId];
                        final role = emp?.role.trim().isNotEmpty == true
                            ? emp!.role
                            : '—';
                        final inStr = _fmtTime(s.signedInAt);
                        final outRaw = s.signedOutAt.trim();
                        final outStr = outRaw.isEmpty
                            ? 'Still on site'
                            : _fmtTime(outRaw);
                        final hrs =
                            formatSignInHoursWorkedForSheet(s, now);
                        final hasNote = s.notes.trim().isNotEmpty;
                        final saving = _busyId == s.id;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.employeeName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          role,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: hasNote
                                        ? 'Edit notes'
                                        : 'Add notes',
                                    onPressed:
                                        saving ? null : () => _editNotes(s),
                                    icon: saving
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            hasNote
                                                ? Icons.sticky_note_2
                                                : Icons
                                                    .sticky_note_2_outlined,
                                            color: hasNote
                                                ? AppColors.accent
                                                : AppColors.navy,
                                          ),
                                  ),
                                ],
                              ),
                              if (hasNote) ...[
                                const SizedBox(height: 6),
                                Text(
                                  s.notes.trim(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 16,
                                runSpacing: 6,
                                children: [
                                  _timeChip(Icons.login, 'In', inStr),
                                  _timeChip(Icons.logout, 'Out', outStr),
                                  Chip(
                                    avatar:
                                        const Icon(Icons.schedule, size: 18),
                                    label: Text('Hours: $hrs'),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Signature',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              _signaturePreview(s.signature),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _rows.isEmpty
                        ? null
                        : () async {
                            final doc = buildFieldSignInDayPdf(
                              workDateYmd: widget.workDateYmd,
                              workDateFormatted: dateFmt,
                              allForDay: _rows,
                              employeeById: _byId,
                              generatedAt: DateTime.now(),
                            );
                            await Printing.layoutPdf(
                              onLayout: (f) async => doc.save(),
                            );
                          },
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('Print'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _timeChip(IconData icon, String label, String value) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: AppColors.navy),
      const SizedBox(width: 6),
      Text(
        '$label: ',
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      Text(
        value,
        style: const TextStyle(fontSize: 13),
      ),
    ],
  );
}
