import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants.dart';
import '../../models/change_order.dart';
import '../../models/project.dart';

List<List<String>> changeOrderCsvData(
  List<ChangeOrder> orders,
  Map<int, Project> byId,
) {
  String proj(int id) {
    final p = byId[id];
    if (p == null) return '$id';
    return p.projectNumber.isEmpty ? p.name : p.projectNumber;
  }

  return [
    const [
      'Number',
      'Project',
      'Title',
      'Status',
      'Reason',
      'Pricing Method',
      'Cost Impact',
      'Schedule Days',
      'Date Submitted',
      'Date Approved',
      'Requested By',
      'Approved By',
    ],
    for (final o in orders)
      [
        o.number,
        proj(o.projectId),
        o.title,
        changeOrderStatusLabel(o.status),
        o.reason,
        o.pricingMethod,
        o.costImpact.toString(),
        o.scheduleImpactDays.toString(),
        o.dateSubmitted,
        o.dateApproved,
        o.requestedBy,
        o.approvedBy,
      ],
  ];
}

String changeOrdersToCsv(List<List<String>> rows) {
  return rows
      .map(
        (row) => row
            .map((cell) {
              if (cell.contains(',') ||
                  cell.contains('"') ||
                  cell.contains('\n')) {
                return '"${cell.replaceAll('"', '""')}"';
              }
              return cell;
            })
            .join(','),
      )
      .join('\n');
}

Future<void> showChangeOrderCsvDialog(BuildContext context, String csv) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Change orders CSV'),
      content: SizedBox(
        width: 520,
        height: 280,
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

Future<void> printChangeOrdersPdf({
  required List<ChangeOrder> orders,
  required Map<int, Project> byId,
  required num approvedTotal,
  required num pendingTotal,
}) async {
  String proj(int id) {
    final p = byId[id];
    if (p == null) return '$id';
    return p.projectNumber.isEmpty ? p.name : p.projectNumber;
  }

  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      build: (ctx) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            '${AppConstants.companyName} — Change Order Log',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Text(
          'Change orders: ${orders.length} · '
          'Approved: ${approvedTotal.toStringAsFixed(2)} · '
          'Pending: ${pendingTotal.toStringAsFixed(2)}',
        ),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: const [
            'Number',
            'Project',
            'Title',
            'Status',
            'Cost',
            'Days',
          ],
          data: [
            for (final o in orders)
              [
                o.number,
                proj(o.projectId),
                o.title,
                changeOrderStatusLabel(o.status),
                o.costImpact.toStringAsFixed(2),
                o.scheduleImpactDays.toString(),
              ],
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
        ),
      ],
    ),
  );
  await Printing.layoutPdf(onLayout: (f) async => doc.save());
}
