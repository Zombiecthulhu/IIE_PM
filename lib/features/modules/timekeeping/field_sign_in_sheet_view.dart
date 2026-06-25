import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/baserow_datetime.dart';
import '../../../core/constants.dart';
import '../../../core/pdf_theme.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/sign_ins_repository.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';
import 'field_sign_in_support.dart';

/// Label shown in the signature column when a row has no signature image.
/// Foreman/office-entered rows say so explicitly; absences are marked.
String signatureFallbackLabel(FieldSignIn s) {
  if (s.isAbsent) return 'Absent';
  final src = s.source.trim();
  if (src.isNotEmpty) {
    final parsed = signInSourceFromString(src);
    if (parsed == SignInSource.foreman) return 'Entered by foreman';
    if (parsed == SignInSource.office) return 'Entered by office';
  }
  return '—';
}

/// Best-effort decode of a stored signature into PNG bytes.
///
/// Tolerates `data:image/...;base64,` prefixes, embedded whitespace/newlines,
/// url-safe base64, and missing padding — any of which would otherwise make
/// `base64Decode` throw and the signature silently render as a text label.
Uint8List? decodeSignatureBytes(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  if (s.startsWith('data:')) {
    final comma = s.indexOf(',');
    if (comma != -1) s = s.substring(comma + 1);
  }
  s = s.replaceAll(RegExp(r'\s'), '');
  s = s.replaceAll('-', '+').replaceAll('_', '/');
  final mod = s.length % 4;
  if (mod != 0) s = s.padRight(s.length + (4 - mod), '=');
  try {
    final bytes = base64Decode(s);
    if (bytes.isEmpty || !_looksLikeImage(bytes)) return null;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// True when [bytes] begin with a known raster-image magic number. Guards the
/// PDF/preview from feeding corrupt data to the image decoder (which would
/// render a broken-image box).
bool _looksLikeImage(Uint8List b) {
  if (b.length < 4) return false;
  // PNG: 89 50 4E 47
  if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return true;
  // JPEG: FF D8 FF
  if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return true;
  // GIF: 47 49 46 38
  if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x38) return true;
  // BMP: 42 4D
  if (b[0] == 0x42 && b[1] == 0x4D) return true;
  return false;
}

String _fmtTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '—';
  final d = parseBaserowSheetDisplayTime(iso.trim());
  if (d == null) return iso.trim();
  return DateFormat.jm().format(d.toLocal());
}

/// Full-day sheet (all sign-ins for the work date) for print/PDF.
Future<pw.Document> buildFieldSignInDayPdf({
  required String workDateYmd,
  required String workDateFormatted,
  required List<FieldSignIn> allForDay,
  required Map<int, Employee> employeeById,
  required DateTime generatedAt,
}) async {
  final rowData = allForDay.map((s) {
    final emp = employeeById[s.employeeId];
    final role = emp?.role.trim().isNotEmpty == true ? emp!.role : '—';
    final inStr = s.isAbsent ? 'ABSENT' : _fmtTime(s.signedInAt);
    final outRaw = s.signedOutAt.trim();
    final outStr = s.isAbsent
        ? '—'
        : (outRaw.isEmpty ? '—' : _fmtTime(outRaw));
    final hrs = s.isAbsent ? '—' : formatSignInHoursWorkedForSheet(s, generatedAt);
    final noteTxt = s.notes.trim();
    final noteShort = noteTxt.isEmpty
        ? '—'
        : (noteTxt.length > 80 ? '${noteTxt.substring(0, 77)}…' : noteTxt);
    pw.Widget sigCell;
    final raw = s.signOutSignature.trim().isNotEmpty
        ? s.signOutSignature.trim()
        : s.signature.trim();
    final bytes = decodeSignatureBytes(raw);
    if (bytes == null) {
      sigCell = pw.Text(
        _pdfSafe(signatureFallbackLabel(s)),
        style: pw.TextStyle(
          fontSize: 7,
          fontStyle: pw.FontStyle.italic,
          color: PdfColors.grey700,
        ),
      );
    } else {
      sigCell = pw.Image(
        pw.MemoryImage(bytes),
        width: 64,
        height: 28,
        fit: pw.BoxFit.contain,
      );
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

  final doc = pw.Document(theme: await pdfUnicodeTheme());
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

/// The built-in Helvetica PDF font has no glyphs for em/en dashes or ellipsis,
/// which render as broken "tofu" boxes. Swap them for ASCII equivalents.
String _pdfSafe(String t) =>
    t.replaceAll('—', '-').replaceAll('–', '-').replaceAll('…', '...');

pw.Widget _pdfHdr(String t) => pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        _pdfSafe(t),
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
      ),
    );

pw.Widget _pdfCell(String t) => pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(_pdfSafe(t), style: const pw.TextStyle(fontSize: 8)),
    );

Widget _signaturePreview(FieldSignIn s) {
  final t = s.signOutSignature.trim().isNotEmpty
      ? s.signOutSignature.trim()
      : s.signature.trim();
  final bytes = decodeSignatureBytes(t);
  if (bytes == null) {
    final label = signatureFallbackLabel(s);
    return Text(
      label == '—' ? 'No signature' : label,
      style: TextStyle(
        fontSize: 12,
        color: Colors.grey.shade600,
        fontStyle: FontStyle.italic,
      ),
    );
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
                              final doc = await buildFieldSignInDayPdf(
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
                        final inStr =
                            s.isAbsent ? 'Absent' : _fmtTime(s.signedInAt);
                        final outRaw = s.signedOutAt.trim();
                        final outStr = s.isAbsent
                            ? '—'
                            : (outRaw.isEmpty
                                ? 'Still on site'
                                : _fmtTime(outRaw));
                        final hrs = s.isAbsent
                            ? '—'
                            : formatSignInHoursWorkedForSheet(s, now);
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
                              _signaturePreview(s),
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
                            final doc = await buildFieldSignInDayPdf(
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
