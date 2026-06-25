import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/pdf_theme.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/daily_time_sheets_repository.dart';
import '../../../data/time_repository.dart';
import '../../../models/daily_time_sheet.dart';
import '../../../models/employee.dart';
import '../../../models/time_entry_line.dart';
import '../../../state/cross_project_providers.dart';
import '../../project/widgets/data_card.dart';
import 'field_sign_in_sheet_view.dart';
import 'field_sign_in_support.dart';
import 'time_reports_pdf.dart';

/// All Daily Time Sheets (765) whose work date is [ymd].
final _sheetsForDateProvider = FutureProvider.autoDispose
    .family<List<DailyTimeSheet>, String>((ref, ymd) async {
  final all =
      await ref.watch(dailyTimeSheetsRepositoryProvider).fetchRecent(limit: 400);
  return all
      .where((s) => s.date.length >= 10 && s.date.substring(0, 10) == ymd)
      .toList();
});

/// Date-based reports with two views: per-day sheets and a weekly job matrix.
class TimeReportsTab extends StatelessWidget {
  const TimeReportsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: Colors.white,
            child: const TabBar(
              labelColor: AppColors.navy,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.accent,
              tabs: [
                Tab(text: 'Daily'),
                Tab(text: 'Weekly'),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _DailyReports(),
                _WeeklyReport(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Daily reports (view/print the sign-in sheet and each foreman's time sheet).
// ---------------------------------------------------------------------------
class _DailyReports extends ConsumerStatefulWidget {
  const _DailyReports();

  @override
  ConsumerState<_DailyReports> createState() => _DailyReportsState();
}

class _DailyReportsState extends ConsumerState<_DailyReports> {
  DateTime _date = DateTime.now();
  bool _busy = false;

  String get _ymd =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _openSignInSheet() async {
    setState(() => _busy = true);
    try {
      final signs = await ref.read(signInsForDateProvider(_ymd).future);
      final employees = await ref.read(allEmployeesProvider.future);
      if (!mounted) return;
      await showFieldSignInSheetViewer(
        context,
        workDateYmd: _ymd,
        workDate: _date,
        allForDay: signs,
        allEmployees: employees,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load sign-in sheet: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<TimeEntryLine>> _linesFor(int sheetId) {
    return ref.read(timeRepositoryProvider).fetchByDailyTimeSheet(sheetId);
  }

  Future<void> _printSheet(DailyTimeSheet sheet) async {
    try {
      final lines = await _linesFor(sheet.id);
      final doc = await buildDailyTimeSheetPdf(
        sheet: sheet,
        lines: lines,
        generatedAt: DateTime.now(),
      );
      await Printing.layoutPdf(onLayout: (_) async => doc.save());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Print failed: $e')),
        );
      }
    }
  }

  Future<void> _viewSheet(DailyTimeSheet sheet) async {
    List<TimeEntryLine> lines;
    try {
      lines = await _linesFor(sheet.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load lines: $e')),
        );
      }
      return;
    }
    if (!mounted) return;
    final totalReg = lines.fold<num>(0, (a, l) => a + l.regularHours);
    final totalOt = lines.fold<num>(0, (a, l) => a + l.overtimeHours);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${sheet.foremanName} · ${sheet.status}'),
        content: SizedBox(
          width: 480,
          child: lines.isEmpty
              ? const Text('No time lines on this sheet.')
              : SingleChildScrollView(
                  child: DataTable(
                    columnSpacing: 16,
                    columns: const [
                      DataColumn(label: Text('Employee')),
                      DataColumn(label: Text('Project')),
                      DataColumn(label: Text('Reg')),
                      DataColumn(label: Text('OT')),
                    ],
                    rows: [
                      for (final l in lines)
                        DataRow(cells: [
                          DataCell(Text(l.employeeName)),
                          DataCell(Text(l.projectNumber)),
                          DataCell(Text(
                            l.isAbsent ? 'Abs' : '${l.regularHours}',
                          )),
                          DataCell(Text('${l.overtimeHours}')),
                        ]),
                    ],
                  ),
                ),
        ),
        actions: [
          Text(
            'Reg $totalReg · OT $totalOt',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _printSheet(sheet);
            },
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sheetsAsync = ref.watch(_sheetsForDateProvider(_ymd));
    final signsAsync = ref.watch(signInsForDateProvider(_ymd));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'REPORT DATE',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormat.yMMMEd().format(_date),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: _busy ? null : _pickDate,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Change date'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DataCard(
            title: 'Sign-in sheet',
            icon: Icons.how_to_reg_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                signsAsync.when(
                  loading: () => const Text('Loading…'),
                  error: (e, _) => Text('Error: $e'),
                  data: (signs) => Text(
                    '${signs.length} sign-in record(s) for this day.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _openSignInSheet,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('View / print sign-in sheet'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DataCard(
            title: 'Daily time sheets',
            icon: Icons.assignment_outlined,
            child: sheetsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(8),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('Error: $e'),
              data: (sheets) {
                if (sheets.isEmpty) {
                  return const Text('No time sheets submitted for this day.');
                }
                return Column(
                  children: [
                    for (final s in sheets)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          s.status.toLowerCase() == 'draft'
                              ? Icons.edit_note
                              : Icons.check_circle,
                          color: s.status.toLowerCase() == 'draft'
                              ? AppColors.statusPending
                              : AppColors.statusActive,
                        ),
                        title: Text(s.foremanName),
                        subtitle: Text(s.status),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.print_outlined),
                              tooltip: 'Print',
                              onPressed: () => _printSheet(s),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              tooltip: 'View',
                              onPressed: () => _viewSheet(s),
                            ),
                          ],
                        ),
                        onTap: () => _viewSheet(s),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Weekly report — one block per person (name, classification, week range),
// with a Job # / Notes / Mon–Sun / Total grid and daily subtotals.
// ---------------------------------------------------------------------------
const Color _otColor = Color(0xFFC2410C); // deep orange for overtime emphasis
const Color _absColor = Color(0xFFB91C1C); // red for absences
const String _noJobLabel = '(no job #)';

class _DayCell {
  num reg = 0;
  num ot = 0;
  bool absent = false;
  num get total => reg + ot;
  bool get isEmpty => reg == 0 && ot == 0 && !absent;
}

/// One job a person worked during the week, split across days.
class _JobWeek {
  _JobWeek(this.job);
  final String job;
  final Map<int, _DayCell> byDay = {};
  final Set<String> notes = {};

  num get totalReg => byDay.values.fold<num>(0, (a, c) => a + c.reg);
  num get totalOt => byDay.values.fold<num>(0, (a, c) => a + c.ot);
  num get total => totalReg + totalOt;
  bool get hasContent =>
      total > 0 || byDay.values.any((c) => c.absent);
}

class _PersonWeek {
  _PersonWeek(this.employeeId, this.employeeName, this.classification);
  final int employeeId;
  final String employeeName;
  final String classification;
  final Map<String, _JobWeek> jobs = {};

  List<_JobWeek> sortedJobs() =>
      jobs.values.toList()..sort((a, b) => _compareJob(a.job, b.job));

  _DayCell daySubtotal(int day) {
    final c = _DayCell();
    for (final jw in jobs.values) {
      final d = jw.byDay[day];
      if (d == null) continue;
      c.reg += d.reg;
      c.ot += d.ot;
      if (d.absent) c.absent = true;
    }
    return c;
  }

  num get totalReg =>
      jobs.values.fold<num>(0, (a, j) => a + j.totalReg);
  num get totalOt => jobs.values.fold<num>(0, (a, j) => a + j.totalOt);
}

class _WeekData {
  _WeekData(this.people);
  final List<_PersonWeek> people;
  bool get isEmpty => people.isEmpty;
}

int _compareJob(String a, String b) {
  if (a == _noJobLabel) return 1;
  if (b == _noJobLabel) return -1;
  final an = int.tryParse(a);
  final bn = int.tryParse(b);
  if (an != null && bn != null) return an.compareTo(bn);
  return a.toLowerCase().compareTo(b.toLowerCase());
}

class _WeeklyReport extends ConsumerStatefulWidget {
  const _WeeklyReport();

  @override
  ConsumerState<_WeeklyReport> createState() => _WeeklyReportState();
}

class _WeeklyReportState extends ConsumerState<_WeeklyReport> {
  late DateTime _weekStart;

  @override
  void initState() {
    super.initState();
    _weekStart = _mondayOf(DateTime.now());
  }

  static DateTime _mondayOf(DateTime d) {
    final dd = DateTime(d.year, d.month, d.day);
    return dd.subtract(Duration(days: dd.weekday - 1));
  }

  DateTime get _weekEnd => _weekStart.add(const Duration(days: 6));

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String get _weekLabel {
    final s = _weekStart;
    final e = _weekEnd;
    final sameYear = s.year == e.year;
    final startTxt =
        sameYear ? DateFormat.MMMd().format(s) : DateFormat.yMMMd().format(s);
    final endTxt = DateFormat.yMMMd().format(e);
    return '$startTxt – $endTxt';
  }

  List<String> _dayLabels() => [
        for (var i = 0; i < 7; i++)
          DateFormat('EEE d').format(_weekStart.add(Duration(days: i))),
      ];

  void _shiftWeek(int weeks) {
    setState(() => _weekStart = _weekStart.add(Duration(days: 7 * weeks)));
  }

  Future<void> _pickWeek() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _weekStart,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
      helpText: 'Pick any day in the week',
    );
    if (d != null) setState(() => _weekStart = _mondayOf(d));
  }

  _WeekData _aggregate(List<TimeEntryLine> lines, List<Employee> employees) {
    final empById = {for (final e in employees) e.id: e};
    final startYmd = _ymd(_weekStart);
    final endYmd = _ymd(_weekEnd);
    final byId = <int, _PersonWeek>{};

    for (final l in lines) {
      final raw = l.date.trim();
      if (raw.length < 10) continue;
      final ymd = raw.substring(0, 10);
      if (ymd.compareTo(startYmd) < 0 || ymd.compareTo(endYmd) > 0) continue;
      final dayIdx = DateTime.parse(ymd).difference(_weekStart).inDays;
      if (dayIdx < 0 || dayIdx > 6) continue;

      final emp = empById[l.employeeId];
      final person = byId.putIfAbsent(
        l.employeeId,
        () => _PersonWeek(
          l.employeeId,
          l.employeeName,
          emp?.role.trim() ?? '',
        ),
      );
      final job =
          l.projectNumber.trim().isEmpty ? _noJobLabel : l.projectNumber.trim();
      final jw = person.jobs.putIfAbsent(job, () => _JobWeek(job));
      if (l.notes.trim().isNotEmpty) jw.notes.add(l.notes.trim());
      final cell = jw.byDay.putIfAbsent(dayIdx, () => _DayCell());
      if (l.isAbsent) {
        cell.absent = true;
      } else {
        cell.reg += l.regularHours;
        cell.ot += l.overtimeHours;
      }
    }

    // Drop empty jobs / empty people.
    for (final p in byId.values) {
      p.jobs.removeWhere((_, jw) => !jw.hasContent);
    }
    final people = byId.values.where((p) => p.jobs.isNotEmpty).toList()
      ..sort((a, b) {
        final ea = empById[a.employeeId];
        final eb = empById[b.employeeId];
        if (ea != null && eb != null) {
          return compareEmployeesByLastName(ea, eb);
        }
        return lastNameFromFullName(a.employeeName)
            .toLowerCase()
            .compareTo(lastNameFromFullName(b.employeeName).toLowerCase());
      });
    return _WeekData(people);
  }

  Future<void> _print(_WeekData data) async {
    try {
      final doc = await _buildWeeklyPdf(
        weekLabel: _weekLabel,
        dayLabels: _dayLabels(),
        data: data,
        generatedAt: DateTime.now(),
      );
      await Printing.layoutPdf(onLayout: (_) async => doc.save());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Print failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final linesAsync = ref.watch(allTimeEntriesProvider);
    final empsAsync = ref.watch(allEmployeesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _navBar(),
        Expanded(
          child: linesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
            data: (lines) => empsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (emps) => _body(_aggregate(lines, emps)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _navBar() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous week',
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            onPressed: () => _shiftWeek(-1),
          ),
          Expanded(
            child: GestureDetector(
              onTap: _pickWeek,
              child: Column(
                children: [
                  Text(
                    'WEEK',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _weekLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next week',
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: () => _shiftWeek(1),
          ),
          TextButton(
            onPressed: () =>
                setState(() => _weekStart = _mondayOf(DateTime.now())),
            child: const Text(
              'This week',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(_WeekData data) {
    if (data.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No time recorded for this week.'),
        ),
      );
    }
    final dayLabels = _dayLabels();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Hours per job per day. Overtime in orange, absences in red.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _print(data),
                icon: const Icon(Icons.print, size: 18),
                label: const Text('Print'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: data.people.length,
            separatorBuilder: (_, index) => const SizedBox(height: 16),
            itemBuilder: (_, i) => _personBlock(data.people[i], dayLabels),
          ),
        ),
      ],
    );
  }

  Widget _personBlock(_PersonWeek p, List<String> dayLabels) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Block header: name · classification · week range.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.06),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.employeeName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        p.classification.isEmpty
                            ? 'Classification: —'
                            : p.classification,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _weekLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _personTable(p, dayLabels),
          ),
        ],
      ),
    );
  }

  Widget _personTable(_PersonWeek p, List<String> dayLabels) {
    DataColumn numCol(String t) => DataColumn(
          label: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
          numeric: true,
        );

    final jobs = p.sortedJobs();
    return DataTable(
      columnSpacing: 16,
      headingRowHeight: 38,
      dataRowMinHeight: 38,
      dataRowMaxHeight: 64,
      headingRowColor:
          WidgetStateProperty.all(AppColors.navy.withValues(alpha: 0.04)),
      columns: [
        const DataColumn(
          label: Text('Job #',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        const DataColumn(
          label: Text('Notes',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        for (final d in dayLabels) numCol(d),
        numCol('Total'),
      ],
      rows: [
        for (final jw in jobs)
          DataRow(cells: [
            DataCell(Text(jw.job,
                style: const TextStyle(fontWeight: FontWeight.w600))),
            DataCell(_notesCell(jw.notes)),
            for (var i = 0; i < 7; i++) DataCell(_dayCell(jw.byDay[i])),
            DataCell(_totalCell(jw.totalReg, jw.totalOt, bold: true)),
          ]),
        DataRow(
          color:
              WidgetStateProperty.all(AppColors.navy.withValues(alpha: 0.06)),
          cells: [
            const DataCell(
              Text('Subtotal', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            const DataCell(Text('')),
            for (var i = 0; i < 7; i++)
              DataCell(_dayCell(p.daySubtotal(i), bold: true)),
            DataCell(_totalCell(p.totalReg, p.totalOt, bold: true)),
          ],
        ),
      ],
    );
  }

  Widget _notesCell(Set<String> notes) {
    if (notes.isEmpty) {
      return const Text('—', style: TextStyle(color: AppColors.textSecondary));
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 180),
      child: Text(
        notes.join('; '),
        style: const TextStyle(fontSize: 11),
        softWrap: true,
      ),
    );
  }

  Widget _dayCell(_DayCell? c, {bool bold = false}) {
    if (c == null || c.isEmpty) {
      return const Text('—', style: TextStyle(color: AppColors.textSecondary));
    }
    final children = <Widget>[];
    if (c.total > 0) {
      children.add(Text(
        _fmt(c.total),
        style: TextStyle(
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          color: c.ot > 0 ? _otColor : AppColors.navy,
        ),
      ));
      if (c.ot > 0) {
        children.add(Text(
          'OT ${_fmt(c.ot)}',
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: _otColor,
          ),
        ));
      }
    }
    if (c.absent) {
      children.add(Container(
        margin: const EdgeInsets.only(top: 1),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: _absColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text(
          'ABS',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _absColor,
          ),
        ),
      ));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: children,
    );
  }

  Widget _totalCell(num reg, num ot, {bool bold = false}) {
    if (reg == 0 && ot == 0) {
      return const Text('—', style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          _fmt(reg + ot),
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        if (ot > 0)
          Container(
            margin: const EdgeInsets.only(top: 1),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: _otColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _otColor.withValues(alpha: 0.5)),
            ),
            child: Text(
              'OT ${_fmt(ot)}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: _otColor,
              ),
            ),
          ),
      ],
    );
  }
}

String _fmt(num v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2);
}

// ---------------------------------------------------------------------------
// Weekly PDF — one block per person (name, classification, week range).
// ---------------------------------------------------------------------------
Future<pw.Document> _buildWeeklyPdf({
  required String weekLabel,
  required List<String> dayLabels,
  required _WeekData data,
  required DateTime generatedAt,
}) async {
  final doc = pw.Document(theme: await pdfUnicodeTheme());

  const otOrange = PdfColor.fromInt(0xFFC2410C);
  const otFill = PdfColor.fromInt(0xFFFCE3D2);
  const absRed = PdfColor.fromInt(0xFFB91C1C);
  const absFill = PdfColor.fromInt(0xFFF7D7D7);

  pw.Widget dayCell(_DayCell? c, {bool bold = false}) {
    if (c == null || c.isEmpty) {
      return pw.Text('-', style: const pw.TextStyle(fontSize: 8));
    }
    final children = <pw.Widget>[];
    if (c.total > 0) {
      children.add(pw.Text(
        _fmt(c.total),
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: c.ot > 0 ? otOrange : PdfColors.black,
        ),
      ));
      if (c.ot > 0) {
        children.add(pw.Text('OT ${_fmt(c.ot)}',
            style: pw.TextStyle(
                fontSize: 6,
                fontWeight: pw.FontWeight.bold,
                color: otOrange)));
      }
    }
    if (c.absent) {
      children.add(pw.Container(
        margin: const pw.EdgeInsets.only(top: 1),
        padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        decoration: pw.BoxDecoration(
          color: absFill,
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Text('ABS',
            style: pw.TextStyle(
                fontSize: 6, fontWeight: pw.FontWeight.bold, color: absRed)),
      ));
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: children,
    );
  }

  pw.Widget totalCell(num reg, num ot, {bool bold = false}) {
    if (reg == 0 && ot == 0) {
      return pw.Text('-', style: const pw.TextStyle(fontSize: 8));
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Text(_fmt(reg + ot),
            style: pw.TextStyle(
                fontSize: 9,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        if (ot > 0)
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 1),
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            decoration: pw.BoxDecoration(
              color: otFill,
              borderRadius: pw.BorderRadius.circular(2),
            ),
            child: pw.Text('OT ${_fmt(ot)}',
                style: pw.TextStyle(
                    fontSize: 6,
                    fontWeight: pw.FontWeight.bold,
                    color: otOrange)),
          ),
      ],
    );
  }

  pw.Widget hCell(String t, {pw.Alignment align = pw.Alignment.centerLeft}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(3),
        child: pw.Align(
          alignment: align,
          child: pw.Text(t,
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
        ),
      );

  pw.Widget dCell(pw.Widget child) =>
      pw.Padding(padding: const pw.EdgeInsets.all(3), child: child);

  final columnWidths = <int, pw.TableColumnWidth>{
    0: const pw.FlexColumnWidth(1.3), // Job #
    1: const pw.FlexColumnWidth(3.0), // Notes
    for (var i = 0; i < 7; i++) i + 2: const pw.FlexColumnWidth(1),
    9: const pw.FlexColumnWidth(1.3), // Total
  };

  pw.Widget personBlock(_PersonWeek p) {
    final jobs = p.sortedJobs();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 10),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.RichText(
                text: pw.TextSpan(
                  children: [
                    pw.TextSpan(
                      text: p.employeeName,
                      style: pw.TextStyle(
                          fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.TextSpan(
                      text: p.classification.isEmpty
                          ? '   (classification: -)'
                          : '   ${p.classification}',
                      style: const pw.TextStyle(
                          fontSize: 9, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ),
            ),
            pw.Text(weekLabel,
                style: const pw.TextStyle(
                    fontSize: 9, color: PdfColors.grey700)),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: columnWidths,
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey300),
              children: [
                hCell('Job #'),
                hCell('Notes'),
                for (final d in dayLabels)
                  hCell(d, align: pw.Alignment.centerRight),
                hCell('Total', align: pw.Alignment.centerRight),
              ],
            ),
            for (final jw in jobs)
              pw.TableRow(
                children: [
                  dCell(pw.Text(jw.job,
                      style: const pw.TextStyle(fontSize: 8))),
                  dCell(pw.Text(jw.notes.join('; '),
                      style: const pw.TextStyle(fontSize: 7))),
                  for (var i = 0; i < 7; i++) dCell(dayCell(jw.byDay[i])),
                  dCell(totalCell(jw.totalReg, jw.totalOt, bold: true)),
                ],
              ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                dCell(pw.Text('Subtotal',
                    style: pw.TextStyle(
                        fontSize: 8, fontWeight: pw.FontWeight.bold))),
                dCell(pw.Text('')),
                for (var i = 0; i < 7; i++)
                  dCell(dayCell(p.daySubtotal(i), bold: true)),
                dCell(totalCell(p.totalReg, p.totalOt, bold: true)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter.landscape,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            'Weekly Time Report  -  $weekLabel',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Text(
          'Hours per job per day. Overtime in orange, absences in red (ABS).',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        for (final p in data.people) personBlock(p),
        pw.SizedBox(height: 14),
        pw.Text(
          'Generated ${DateFormat.yMMMd().add_jm().format(generatedAt)}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );
  return doc;
}
