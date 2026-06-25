import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/baserow_datetime.dart';
import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/daily_time_sheets_repository.dart';
import '../../../data/time_repository.dart';
import '../../../models/daily_time_sheet.dart';
import '../../../models/employee.dart';
import '../../../models/project.dart';
import '../../../models/time_entry_line.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/projects_provider.dart';
import '../../../shell/select_project_dialog.dart';
import 'field_sign_in_support.dart';
import 'time_sheet_editor_page.dart';

/// Spreadsheet-style bulk entry for one Daily Time Sheet (765).
///
/// New sheets are built in memory from the day's sign-ins and are NOT written to
/// Baserow until the user presses **Save draft** or **Submit** (no auto-save).
class TimesheetGridPage extends ConsumerStatefulWidget {
  const TimesheetGridPage({
    super.key,
    this.sheet,
    required this.date,
    required this.foremanId,
    required this.foremanName,
  });

  /// Existing persisted sheet, or null for a brand-new (unsaved) sheet.
  final DailyTimeSheet? sheet;

  /// Work date (yyyy-mm-dd) used to seed a new sheet and create it on save.
  final String date;
  final int foremanId;
  final String foremanName;

  @override
  ConsumerState<TimesheetGridPage> createState() => _TimesheetGridPageState();
}

class _GridRow {
  _GridRow({
    required this.key,
    required this.lineId,
    required this.employeeId,
    required this.employeeName,
    required this.projectId,
    required this.projectNumber,
    required this.reg,
    required this.ot,
    required this.absent,
    required this.notes,
    required this.dirty,
  });

  /// Stable local id for selection (unsaved rows all have lineId 0).
  final int key;
  /// Persisted 766 row id; 0 until saved.
  int lineId;
  final int employeeId;
  final String employeeName;
  int projectId;
  String projectNumber;
  num reg;
  num ot;
  bool absent;
  String notes;
  bool dirty;
  bool selected = false;
}

class _TimesheetGridPageState extends ConsumerState<TimesheetGridPage> {
  List<_GridRow>? _rows;
  List<Project>? _projects;
  List<Employee>? _employees;
  DailyTimeSheet? _sheet;
  var _loading = false;
  var _saving = false;
  var _keySeq = 0;
  final _selectedKeys = <int>{};

  @override
  void initState() {
    super.initState();
    _sheet = widget.sheet;
    _load();
  }

  bool get _readOnly =>
      (_sheet?.status ?? '').trim().toLowerCase() == 'submitted';

  int _nextKey() => ++_keySeq;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final projects = await ref.read(projectsProvider.future);
      final employees = await ref.read(allEmployeesProvider.future);
      List<_GridRow> rows;
      if (_sheet != null) {
        final lines = await ref
            .read(timeRepositoryProvider)
            .fetchByDailyTimeSheet(_sheet!.id);
        rows = lines
            .map(
              (l) => _GridRow(
                key: _nextKey(),
                lineId: l.id,
                employeeId: l.employeeId,
                employeeName: l.employeeName,
                projectId: l.projectId,
                projectNumber: l.projectNumber,
                reg: l.regularHours,
                ot: l.overtimeHours,
                absent: l.isAbsent,
                notes: l.notes,
                dirty: false,
              ),
            )
            .toList();
      } else {
        rows = await _buildSeedRows(employees, projects);
      }
      _sortRowsBy(rows, employees);
      if (mounted) {
        setState(() {
          _rows = rows;
          _projects = projects;
          _employees = employees;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Load failed: $e')),
        );
      }
    }
  }

  /// Builds in-memory starter rows from the day's sign-ins (one per employee),
  /// with hours auto-calculated from sign-in/out times. Nothing is persisted.
  Future<List<_GridRow>> _buildSeedRows(
    List<Employee> employees,
    List<Project> projects,
  ) async {
    final signs = await ref.read(signInsForDateProvider(widget.date).future);
    if (signs.isEmpty) return [];
    final byId = {for (final e in employees) e.id: e};
    final proj = _defaultProject(projects);

    final absentByEmp = <int, bool>{};
    final hoursByEmp = <int, num>{};
    for (final s in signs) {
      absentByEmp[s.employeeId] =
          (absentByEmp[s.employeeId] ?? false) || s.isAbsent;
      if (s.isAbsent) continue;
      final inAt = parseBaserowStoredDateTime(s.signedInAt);
      final outRaw = s.signedOutAt.trim();
      if (inAt == null || outRaw.isEmpty) continue;
      final outAt = parseBaserowStoredDateTime(outRaw);
      if (outAt == null) continue;
      hoursByEmp[s.employeeId] =
          (hoursByEmp[s.employeeId] ?? 0) + _computePaidHours(inAt, outAt);
    }

    final ids = signs.map((s) => s.employeeId).toSet().toList();
    final rows = <_GridRow>[];
    for (final eid in ids) {
      final e = byId[eid];
      if (e == null || !e.active) continue;
      final absent = absentByEmp[eid] ?? false;
      rows.add(_GridRow(
        key: _nextKey(),
        lineId: 0,
        employeeId: eid,
        employeeName: e.name,
        projectId: proj?.id ?? 0,
        projectNumber: proj?.projectNumber ?? '',
        reg: absent ? 0 : (hoursByEmp[eid] ?? 0),
        ot: 0,
        absent: absent,
        notes: '',
        dirty: true,
      ));
    }
    return rows;
  }

  Project? _defaultProject(List<Project> projects) {
    if (projects.isEmpty) return null;
    bool looksActive(Project p) {
      final s = p.status.toLowerCase();
      return s.contains('active') && !s.contains('hold');
    }

    final active = projects.where(looksActive).toList();
    final pool = active.isNotEmpty ? active : List<Project>.from(projects);
    pool.sort((a, b) => a.projectNumber.compareTo(b.projectNumber));
    return pool.first;
  }

  /// Paid hours: gross minus a 30-min unpaid lunch when the span exceeds 6h,
  /// snapped to the nearest 15-minute increment.
  num _computePaidHours(DateTime inAt, DateTime outAt) {
    var minutes = outAt.difference(inAt).inMinutes;
    if (minutes <= 0) return 0;
    if (minutes > 6 * 60) minutes -= 30;
    if (minutes < 0) minutes = 0;
    const step = AppConstants.timeIncrementMinutes;
    final rounded = (minutes / step).round() * step;
    return rounded / 60;
  }

  /// Orders rows alphabetically by last name and keeps each person's lines
  /// (e.g. split-project rows) grouped together.
  void _sortRowsBy(List<_GridRow> rows, List<Employee> employees) {
    final byId = {for (final e in employees) e.id: e};
    rows.sort((a, b) {
      final ea = byId[a.employeeId];
      final eb = byId[b.employeeId];
      final c = (ea != null && eb != null)
          ? compareEmployeesByLastName(ea, eb)
          : lastNameFromFullName(a.employeeName)
              .toLowerCase()
              .compareTo(lastNameFromFullName(b.employeeName).toLowerCase());
      if (c != 0) return c;
      if (a.employeeId != b.employeeId) {
        return a.employeeId.compareTo(b.employeeId);
      }
      final p = a.projectNumber
          .toLowerCase()
          .compareTo(b.projectNumber.toLowerCase());
      if (p != 0) return p;
      return a.key.compareTo(b.key);
    });
  }

  /// Creates the 765 sheet on first save (with a dedupe re-check). Returns null
  /// if the sheet could not be resolved.
  Future<DailyTimeSheet?> _ensureSheet() async {
    if (_sheet != null) return _sheet;
    final repo = ref.read(dailyTimeSheetsRepositoryProvider);
    var sheet = await repo.findSheet(date: widget.date, foremanId: widget.foremanId);
    sheet ??= await repo.create(
      DailyTimeSheetInput(date: widget.date, foremanId: widget.foremanId),
    );
    _sheet = sheet;
    return sheet;
  }

  String _lineName(Employee e, Project p) {
    final short = e.firstName.trim().isNotEmpty
        ? e.firstName.trim()
        : (e.name.split(' ').isNotEmpty ? e.name.split(' ').first : e.name);
    return '$short · ${p.projectNumber}';
  }

  /// Persists the sheet and all rows. Returns false on failure.
  Future<bool> _persistAll({bool showSnack = true}) async {
    final rows = _rows;
    if (rows == null) return false;
    setState(() => _saving = true);
    try {
      final sheet = await _ensureSheet();
      if (sheet == null) {
        throw Exception('Could not create the time sheet');
      }
      final repo = ref.read(timeRepositoryProvider);
      for (final r in rows) {
        if (r.lineId != 0 && !r.dirty) continue;
        final emp = _employees?.cast<Employee?>().firstWhere(
              (e) => e?.id == r.employeeId,
              orElse: () => null,
            );
        final proj = _projects?.cast<Project?>().firstWhere(
              (p) => p?.id == r.projectId,
              orElse: () => null,
            );
        if (proj == null) continue;
        final input = TimeEntryLineInput(
          name: emp != null ? _lineName(emp, proj) : r.employeeName,
          dailyTimeSheetId: sheet.id,
          employeeId: r.employeeId,
          projectId: r.projectId,
          regularHours: r.reg,
          overtimeHours: r.ot,
          notes: r.notes,
          isAbsent: r.absent,
        );
        if (r.lineId == 0) {
          final created = await repo.createLine(input);
          r.lineId = created.id;
        } else {
          await repo.updateLine(r.lineId, input);
        }
        r.dirty = false;
      }
      ref.invalidate(allTimeEntriesProvider);
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Draft saved'),
            backgroundColor: AppColors.statusActive,
          ),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveDraft() async {
    await _persistAll();
    if (mounted) setState(() {});
  }

  Future<void> _submit() async {
    final ok = await _persistAll(showSnack: false);
    if (!ok || !mounted || _sheet == null) return;
    try {
      await ref.read(dailyTimeSheetsRepositoryProvider).update(
            sheetId: _sheet!.id,
            status: 'Submitted',
          );
      setState(() {
        _sheet = DailyTimeSheet(
          id: _sheet!.id,
          date: _sheet!.date,
          foremanId: _sheet!.foremanId,
          foremanName: _sheet!.foremanName,
          status: 'Submitted',
          notes: _sheet!.notes,
        );
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sheet submitted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Submit failed: $e')),
        );
      }
    }
  }

  /// Adds another (unsaved) row for the same person so they can split hours
  /// across a second project. Persisted only on Save draft / Submit.
  void _splitProject(_GridRow row) {
    if (_readOnly) return;
    setState(() {
      _rows?.add(_GridRow(
        key: _nextKey(),
        lineId: 0,
        employeeId: row.employeeId,
        employeeName: row.employeeName,
        projectId: row.projectId,
        projectNumber: row.projectNumber,
        reg: 0,
        ot: 0,
        absent: false,
        notes: '',
        dirty: true,
      ));
      if (_rows != null) {
        _sortRowsBy(_rows!, _employees ?? const []);
      }
    });
  }

  void _applyProjectToSelected(int projectId, String projectNumber) {
    setState(() {
      for (final r in _rows ?? const []) {
        if (_selectedKeys.contains(r.key)) {
          r.projectId = projectId;
          r.projectNumber = projectNumber;
          r.dirty = true;
        }
      }
    });
  }

  void _applyRegToSelected(num hours) {
    setState(() {
      for (final r in _rows ?? const []) {
        if (_selectedKeys.contains(r.key)) {
          r.reg = hours;
          r.dirty = true;
        }
      }
    });
  }

  void _markAbsentSelected() {
    setState(() {
      for (final r in _rows ?? const []) {
        if (_selectedKeys.contains(r.key)) {
          r.absent = true;
          r.reg = 0;
          r.ot = 0;
          r.dirty = true;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Timesheet · ${widget.date} · ${widget.foremanName}'
          '${_sheet == null ? ' · (unsaved)' : ''}',
        ),
        actions: [
          if (!_readOnly) ...[
            TextButton(
              onPressed: _saving ? null : _saveDraft,
              child: const Text('Save draft'),
            ),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: const Text('Submit'),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.list_alt),
            tooltip: 'Line editor (saves draft first)',
            onPressed: _saving
                ? null
                : () async {
                    final navigator = Navigator.of(context);
                    final saved = await _persistAll(showSnack: false);
                    if (!saved || !mounted || _sheet == null) return;
                    await navigator.push<void>(
                      MaterialPageRoute(
                        builder: (_) => TimeSheetEditorPage(sheet: _sheet!),
                      ),
                    );
                    _load();
                  },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (!_readOnly)
                  _BulkToolbar(
                    hasSelection: _selectedKeys.isNotEmpty,
                    onApplyProject: _applyProjectToSelected,
                    onApplyReg: _applyRegToSelected,
                    onMarkAbsent: _markAbsentSelected,
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SingleChildScrollView(
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(
                          AppColors.navy.withValues(alpha: 0.08),
                        ),
                        columns: [
                          if (!_readOnly)
                            const DataColumn(label: Text('')),
                          const DataColumn(label: Text('Employee')),
                          const DataColumn(label: Text('Project')),
                          const DataColumn(label: Text('Reg')),
                          const DataColumn(label: Text('OT')),
                          const DataColumn(label: Text('Absent')),
                          const DataColumn(label: Text('Notes')),
                          if (!_readOnly)
                            const DataColumn(label: Text('')),
                        ],
                        rows: [
                          for (final r in _rows ?? const [])
                            DataRow(
                              selected: _selectedKeys.contains(r.key),
                              onSelectChanged: _readOnly
                                  ? null
                                  : (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selectedKeys.add(r.key);
                                        } else {
                                          _selectedKeys.remove(r.key);
                                        }
                                      });
                                    },
                              cells: [
                                if (!_readOnly)
                                  DataCell(
                                    Checkbox(
                                      value: _selectedKeys.contains(r.key),
                                      onChanged: (v) {
                                        setState(() {
                                          if (v == true) {
                                            _selectedKeys.add(r.key);
                                          } else {
                                            _selectedKeys.remove(r.key);
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                DataCell(Text(r.employeeName)),
                                DataCell(
                                  _readOnly
                                      ? Text(r.projectNumber)
                                      : SizedBox(
                                          width: 130,
                                          child: OutlinedButton(
                                            onPressed: () async {
                                              final p =
                                                  await SelectProjectDialog
                                                      .pick(context);
                                              if (p != null) {
                                                setState(() {
                                                  r.projectId = p.id;
                                                  r.projectNumber =
                                                      p.projectNumber;
                                                  r.dirty = true;
                                                });
                                              }
                                            },
                                            child: Text(
                                              r.projectNumber.isEmpty
                                                  ? 'Select…'
                                                  : r.projectNumber,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ),
                                ),
                                DataCell(_HoursCell(
                                  value: r.reg,
                                  readOnly: _readOnly || r.absent,
                                  onChanged: (v) => setState(() {
                                    r.reg = v;
                                    r.dirty = true;
                                  }),
                                )),
                                DataCell(_HoursCell(
                                  value: r.ot,
                                  readOnly: _readOnly || r.absent,
                                  onChanged: (v) => setState(() {
                                    r.ot = v;
                                    r.dirty = true;
                                  }),
                                )),
                                DataCell(
                                  Checkbox(
                                    value: r.absent,
                                    onChanged: _readOnly
                                        ? null
                                        : (v) => setState(() {
                                              r.absent = v == true;
                                              if (r.absent) {
                                                r.reg = 0;
                                                r.ot = 0;
                                              }
                                              r.dirty = true;
                                            }),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 140,
                                    child: _readOnly
                                        ? Text(r.notes)
                                        : TextFormField(
                                            initialValue: r.notes,
                                            decoration: const InputDecoration(
                                              isDense: true,
                                              border: OutlineInputBorder(),
                                            ),
                                            onChanged: (v) {
                                              r.notes = v;
                                              r.dirty = true;
                                            },
                                          ),
                                  ),
                                ),
                                if (!_readOnly)
                                  DataCell(
                                    IconButton(
                                      icon: const Icon(Icons.call_split, size: 18),
                                      tooltip: 'Split project',
                                      onPressed: () => _splitProject(r),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _HoursCell extends StatefulWidget {
  const _HoursCell({
    required this.value,
    required this.readOnly,
    required this.onChanged,
  });

  final num value;
  final bool readOnly;
  final ValueChanged<num> onChanged;

  @override
  State<_HoursCell> createState() => _HoursCellState();
}

class _HoursCellState extends State<_HoursCell> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _fmt(widget.value));
  }

  @override
  void didUpdateWidget(covariant _HoursCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reflect programmatic changes (e.g. bulk "Set hours") without clobbering
    // what the user is actively typing.
    final current = num.tryParse(_ctrl.text.trim()) ?? 0;
    if (current != widget.value) {
      _ctrl.text = _fmt(widget.value);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static String _fmt(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    if (widget.readOnly) return Text(_fmt(widget.value));
    return SizedBox(
      width: 72,
      child: TextField(
        controller: _ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        decoration: const InputDecoration(
          isDense: true,
          border: OutlineInputBorder(),
        ),
        onChanged: (v) {
          final n = num.tryParse(v.trim()) ?? 0;
          widget.onChanged(n);
        },
      ),
    );
  }
}

class _BulkToolbar extends StatelessWidget {
  const _BulkToolbar({
    required this.hasSelection,
    required this.onApplyProject,
    required this.onApplyReg,
    required this.onMarkAbsent,
  });

  final bool hasSelection;
  final void Function(int projectId, String projectNumber) onApplyProject;
  final void Function(num hours) onApplyReg;
  final VoidCallback onMarkAbsent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.grey.shade100,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Bulk:', style: TextStyle(fontWeight: FontWeight.w700)),
            OutlinedButton(
              onPressed: !hasSelection
                  ? null
                  : () async {
                      final p = await SelectProjectDialog.pick(context);
                      if (p != null) {
                        onApplyProject(p.id, p.projectNumber);
                      }
                    },
              child: const Text('Apply project'),
            ),
            OutlinedButton(
              onPressed: !hasSelection
                  ? null
                  : () async {
                      final hours = await _promptHours(context);
                      if (hours != null) onApplyReg(hours);
                    },
              child: const Text('Set hours'),
            ),
            OutlinedButton(
              onPressed: !hasSelection ? null : onMarkAbsent,
              child: const Text('Mark absent'),
            ),
          ],
        ),
      ),
    );
  }
}

String _fmtHours(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// Prompts for a regular-hours value to apply to the selected rows.
Future<num?> _promptHours(BuildContext context) async {
  final ctrl = TextEditingController(
    text: _fmtHours(AppConstants.defaultWorkdayHours),
  );
  final result = await showDialog<num>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Set regular hours'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        decoration: const InputDecoration(
          labelText: 'Hours',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (v) =>
            Navigator.pop(ctx, num.tryParse(v.trim()) ?? 0),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(ctx, num.tryParse(ctrl.text.trim()) ?? 0),
          child: const Text('Apply'),
        ),
      ],
    ),
  );
  return result;
}
