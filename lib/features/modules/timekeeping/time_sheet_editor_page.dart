import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/daily_time_sheets_repository.dart';
import '../../../models/daily_time_sheet.dart';
import '../../../models/employee.dart';
import '../../../models/project.dart';
import '../../../models/time_entry_line.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/projects_provider.dart';
import '../../../data/time_repository.dart';
import '../../../shell/select_project_dialog.dart';
import 'field_sign_in_support.dart';

/// Edit Time Entry Lines (766) for one Daily Time Sheet (765).
class TimeSheetEditorPage extends ConsumerStatefulWidget {
  const TimeSheetEditorPage({super.key, required this.sheet});

  final DailyTimeSheet sheet;

  @override
  ConsumerState<TimeSheetEditorPage> createState() =>
      _TimeSheetEditorPageState();
}

class _EmployeeLineGroup {
  const _EmployeeLineGroup({
    required this.employeeId,
    required this.displayName,
    required this.role,
    required this.employee,
    required this.lines,
  });

  final int employeeId;
  final String displayName;
  final String role;
  final Employee? employee;
  final List<TimeEntryLine> lines;
}

class _TimeSheetEditorPageState extends ConsumerState<TimeSheetEditorPage> {
  List<TimeEntryLine>? _lines;
  Object? _err;
  var _loading = false;
  var _requested = false;
  DailyTimeSheet? _sheet;
  var _bulkSaveBusy = false;
  var _lineInsertBusy = false;

  /// One key per line id so we can persist all rows from the app bar.
  final Map<int, GlobalKey<_ProjectHoursLineCardState>> _lineCardKeys = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested) return;
    _requested = true;
    _sheet = widget.sheet;
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final repo = ref.read(timeRepositoryProvider);
      final list = await repo.fetchByDailyTimeSheet(_sheet!.id);
      final sorted = List<TimeEntryLine>.from(list);
      _sortLinesByRoleThenProject(sorted);
      if (mounted) {
        setState(() {
          _lines = sorted;
          _loading = false;
          _lineCardKeys
              .removeWhere((id, _) => !sorted.any((l) => l.id == id));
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

  void _sortLinesByRoleThenProject(List<TimeEntryLine> lines) {
    final emps = ref.read(allEmployeesProvider).valueOrNull;
    if (emps == null) return;
    final byId = {for (final e in emps) e.id: e};
    lines.sort((a, b) {
      final ea = byId[a.employeeId];
      final eb = byId[b.employeeId];
      if (ea != null && eb != null) {
        final c = compareEmployeesByLastName(ea, eb);
        if (c != 0) return c;
      } else if (ea != null) {
        return -1;
      } else if (eb != null) {
        return 1;
      }
      final p = a.projectNumber.compareTo(b.projectNumber);
      if (p != 0) return p;
      return a.id.compareTo(b.id);
    });
  }

  List<_EmployeeLineGroup> _employeeLineGroups() {
    if (_lines == null || _lines!.isEmpty) return const [];
    final emps = ref.read(allEmployeesProvider).valueOrNull ?? const [];
    final byId = {for (final e in emps) e.id: e};
    final groups = <_EmployeeLineGroup>[];
    for (final line in _lines!) {
      if (groups.isEmpty || groups.last.employeeId != line.employeeId) {
        final e = byId[line.employeeId];
        groups.add(_EmployeeLineGroup(
          employeeId: line.employeeId,
          displayName: e?.name ?? line.employeeName,
          role: e?.role ?? '',
          employee: e,
          lines: [line],
        ));
      } else {
        final last = groups.removeLast();
        groups.add(_EmployeeLineGroup(
          employeeId: last.employeeId,
          displayName: last.displayName,
          role: last.role,
          employee: last.employee,
          lines: [...last.lines, line],
        ));
      }
    }
    return groups;
  }

  Future<void> _submitSheet() async {
    try {
      await ref.read(dailyTimeSheetsRepositoryProvider).update(
            sheetId: _sheet!.id,
            status: 'Submitted',
          );
      if (!mounted) return;
      setState(() => _sheet = DailyTimeSheet(
            id: _sheet!.id,
            date: _sheet!.date,
            foremanId: _sheet!.foremanId,
            foremanName: _sheet!.foremanName,
            status: 'Submitted',
            notes: _sheet!.notes,
          ));
      ref.invalidate(allTimeEntriesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Time sheet submitted'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Submit failed: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    }
  }

  /// Persists every visible line from the form controls. Returns false if any row fails validation or API error.
  Future<bool> _saveAllLines({bool showSuccessSnack = true}) async {
    final lines = _lines;
    if (lines == null || lines.isEmpty) {
      if (showSuccessSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nothing to save')),
        );
      }
      return true;
    }
    setState(() => _bulkSaveBusy = true);
    try {
      for (final line in lines) {
        final st = _lineCardKeys[line.id]?.currentState;
        if (st == null) continue;
        final ok = await st.persistLine(
          showSnackOnError: false,
          notifyParent: false,
        );
        if (!ok) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Could not save row for ${line.employeeName} · '
                  '${line.projectNumber} — check project and hours.',
                ),
                backgroundColor: Colors.red.shade800,
              ),
            );
          }
          return false;
        }
      }
      ref.invalidate(allTimeEntriesProvider);
      await _refresh();
      if (showSuccessSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All lines saved'),
            backgroundColor: AppColors.statusActive,
          ),
        );
      }
      return true;
    } finally {
      if (mounted) setState(() => _bulkSaveBusy = false);
    }
  }

  Future<void> _submitSheetAfterSave() async {
    final saved = await _saveAllLines(showSuccessSnack: false);
    if (!saved || !mounted) return;
    await _submitSheet();
  }

  static String _autoLineName(Employee e, Project p) {
    final short = e.firstName.trim().isNotEmpty
        ? e.firstName.trim()
        : (e.name.split(' ').isNotEmpty ? e.name.split(' ').first : e.name);
    return '$short · ${p.projectNumber}';
  }

  /// Adds another 766 row for this employee (no dialog). Defaults project from
  /// their last line on this sheet, else first loaded project; hours 0 / 0.
  Future<void> _addLineForEmployee(int employeeId) async {
    if (_sheet == null || _lineInsertBusy || _bulkSaveBusy) return;
    setState(() => _lineInsertBusy = true);
    try {
      final employees = await ref.read(allEmployeesProvider.future);
      final projects = await ref.read(projectsProvider.future);
      if (!mounted) return;

      Employee? emp;
      for (final e in employees) {
        if (e.id == employeeId) {
          emp = e;
          break;
        }
      }
      if (emp == null || !emp.active) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Employee not available')),
          );
        }
        return;
      }

      if (projects.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No projects loaded — cannot add a line'),
            ),
          );
        }
        return;
      }

      TimeEntryLine? lastForEmp;
      for (final line in _lines ?? const <TimeEntryLine>[]) {
        if (line.employeeId == employeeId) lastForEmp = line;
      }

      Project? project;
      if (lastForEmp != null) {
        final prevPid = lastForEmp.projectId;
        for (final p in projects) {
          if (p.id == prevPid) {
            project = p;
            break;
          }
        }
      }
      project ??= projects.first;

      await ref.read(timeRepositoryProvider).createLine(
            TimeEntryLineInput(
              name: _autoLineName(emp, project),
              dailyTimeSheetId: _sheet!.id,
              employeeId: employeeId,
              projectId: project.id,
            ),
          );
      ref.invalidate(allTimeEntriesProvider);
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Line added')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add line: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _lineInsertBusy = false);
    }
  }

  /// Dialog to pick employee, project, and hours for a **new person** on the sheet.
  Future<void> _addLineDialog() async {
    final employees = await ref.read(allEmployeesProvider.future);
    if (!mounted) return;
    final activeEmps = employees.where((e) => e.active).toList()
      ..sort(_empSort);
    final nameCtrl = TextEditingController();
    Employee? emp;
    Project? proj;
    final regCtrl = TextEditingController(
      text: '${AppConstants.defaultWorkdayHours.toInt()}',
    );
    final otCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    var absent = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          return AlertDialog(
            title: const Text('Add person to sheet'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<Employee>(
                      value: emp,
                      decoration: const InputDecoration(
                        labelText: 'Employee',
                        isDense: true,
                      ),
                      items: [
                        for (final e in activeEmps)
                          DropdownMenuItem(
                            value: e,
                            child: Text(
                              e.name,
                              style: const TextStyle(fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setD(() => emp = v),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () async {
                        final p = await SelectProjectDialog.pick(ctx);
                        if (p != null) setD(() => proj = p);
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Project',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          proj == null
                              ? 'Select…'
                              : '${proj!.projectNumber} — ${proj!.name}',
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: regCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Regular hrs',
                              isDense: true,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: otCtrl,
                            decoration: const InputDecoration(
                              labelText: 'OT hrs',
                              isDense: true,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title:
                          const Text('Absent', style: TextStyle(fontSize: 13)),
                      value: absent,
                      onChanged: (v) => setD(() => absent = v ?? false),
                    ),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        isDense: true,
                      ),
                      maxLines: 2,
                    ),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Line label (optional, else auto)',
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: emp != null && proj != null
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true || !mounted || emp == null || proj == null) {
      nameCtrl.dispose();
      regCtrl.dispose();
      otCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    final employee = emp!;
    final project = proj!;

    final dup = (_lines ?? const <TimeEntryLine>[]).any(
      (l) => l.employeeId == employee.id && l.projectId == project.id,
    );
    if (dup) {
      nameCtrl.dispose();
      regCtrl.dispose();
      otCtrl.dispose();
      notesCtrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${employee.name} already has a line for ${project.projectNumber} '
              'on this sheet — edit that row or use Split for a different job.',
            ),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
      return;
    }

    final reg = num.tryParse(regCtrl.text.trim()) ?? 0;
    final ot = num.tryParse(otCtrl.text.trim()) ?? 0;
    final label = nameCtrl.text.trim().isEmpty
        ? _autoLineName(employee, project)
        : nameCtrl.text.trim();

    try {
      await ref.read(timeRepositoryProvider).createLine(
            TimeEntryLineInput(
              name: label,
              dailyTimeSheetId: _sheet!.id,
              employeeId: employee.id,
              projectId: project.id,
              regularHours: reg,
              overtimeHours: ot,
              notes: notesCtrl.text.trim(),
              isAbsent: absent,
            ),
          );
      nameCtrl.dispose();
      regCtrl.dispose();
      otCtrl.dispose();
      notesCtrl.dispose();
      ref.invalidate(allTimeEntriesProvider);
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Line added')),
        );
      }
    } catch (e) {
      nameCtrl.dispose();
      regCtrl.dispose();
      otCtrl.dispose();
      notesCtrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _sheet ?? widget.sheet;
    final isDraft = s.status.toLowerCase() == 'draft';
    final groups = _employeeLineGroups();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.textOnNavy,
        iconTheme: const IconThemeData(color: AppColors.textOnNavy),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Time sheet · ${s.date}',
          style: const TextStyle(
            color: AppColors.textOnNavy,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
        actions: [
          if (isDraft) ...[
            TextButton(
              onPressed: (_loading || _bulkSaveBusy || _lineInsertBusy)
                  ? null
                  : () => _saveAllLines(),
              child: Text(
                'Save all',
                style: TextStyle(
                  color: _loading || _bulkSaveBusy || _lineInsertBusy
                      ? AppColors.textOnNavy.withValues(alpha: 0.5)
                      : AppColors.textOnNavy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: (_loading || _bulkSaveBusy || _lineInsertBusy)
                  ? null
                  : _submitSheetAfterSave,
              child: Text(
                'Submit',
                style: TextStyle(
                  color: _loading || _bulkSaveBusy || _lineInsertBusy
                      ? AppColors.textOnNavy.withValues(alpha: 0.5)
                      : AppColors.textOnNavy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
      floatingActionButton: isDraft
          ? FloatingActionButton.extended(
              onPressed: (_loading || _bulkSaveBusy || _lineInsertBusy)
                  ? null
                  : () => _addLineDialog(),
              icon: const Icon(Icons.person_add),
              label: const Text('Add person'),
            )
          : null,
      body: _loading && _lines == null
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Text('$_err'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      child: Text(
                        '${s.foremanName} · ${s.status}'
                        '${isDraft ? ' — Edit below, then Save all or Submit.' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 72),
                        children: [
                          for (final g in groups)
                            _EmployeeSection(
                              group: g,
                              sheetId: s.id,
                              readOnly: !isDraft,
                              lineCardKeys: _lineCardKeys,
                              insertBusy:
                                  _loading || _bulkSaveBusy || _lineInsertBusy,
                              onChanged: _refresh,
                              onAddLine: () => _addLineForEmployee(g.employeeId),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

int _empSort(Employee a, Employee b) => compareEmployeesByLastName(a, b);

class _EmployeeSection extends StatelessWidget {
  const _EmployeeSection({
    required this.group,
    required this.sheetId,
    required this.readOnly,
    required this.lineCardKeys,
    required this.insertBusy,
    required this.onChanged,
    required this.onAddLine,
  });

  final _EmployeeLineGroup group;
  final int sheetId;
  final bool readOnly;
  final Map<int, GlobalKey<_ProjectHoursLineCardState>> lineCardKeys;
  final bool insertBusy;
  final Future<void> Function() onChanged;
  final VoidCallback onAddLine;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
              border: const Border(
                left: BorderSide(color: AppColors.navy, width: 3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    group.displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (group.role.isNotEmpty)
                  Text(
                    group.role,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (final line in group.lines)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _ProjectHoursLineCard(
                key: lineCardKeys.putIfAbsent(
                  line.id,
                  GlobalKey<_ProjectHoursLineCardState>.new,
                ),
                line: line,
                sheetId: sheetId,
                readOnly: readOnly,
                onChanged: onChanged,
              ),
            ),
          if (!readOnly)
            Padding(
              padding: const EdgeInsets.only(left: 6, top: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: insertBusy ? null : onAddLine,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add line'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProjectHoursLineCard extends ConsumerStatefulWidget {
  const _ProjectHoursLineCard({
    super.key,
    required this.line,
    required this.sheetId,
    required this.readOnly,
    required this.onChanged,
  });

  final TimeEntryLine line;
  final int sheetId;
  final bool readOnly;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<_ProjectHoursLineCard> createState() =>
      _ProjectHoursLineCardState();
}

class _ProjectHoursLineCardState extends ConsumerState<_ProjectHoursLineCard> {
  late TextEditingController _reg;
  late TextEditingController _ot;
  late TextEditingController _notes;
  late bool _absent;
  Project? _selectedProject;

  @override
  void initState() {
    super.initState();
    final l = widget.line;
    _reg = TextEditingController(text: l.regularHours.toString());
    _ot = TextEditingController(text: l.overtimeHours.toString());
    _notes = TextEditingController(text: l.notes);
    _absent = l.isAbsent;
  }

  @override
  void didUpdateWidget(covariant _ProjectHoursLineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.line.id != widget.line.id) return;
    final o = oldWidget.line;
    final n = widget.line;
    if (o.regularHours != n.regularHours) {
      _reg.text = n.regularHours.toString();
    }
    if (o.overtimeHours != n.overtimeHours) {
      _ot.text = n.overtimeHours.toString();
    }
    if (o.notes != n.notes) {
      _notes.text = n.notes;
    }
    if (o.isAbsent != n.isAbsent) {
      _absent = n.isAbsent;
    }
    if (o.projectId != n.projectId) {
      _selectedProject = null;
    }
  }

  @override
  void dispose() {
    _reg.dispose();
    _ot.dispose();
    _notes.dispose();
    super.dispose();
  }

  Project? _projectFromList(List<Project> projects, TimeEntryLine l) {
    for (final p in projects) {
      if (p.id == l.projectId) return p;
    }
    return null;
  }

  /// Writes this row to the API. Used by the app bar **Save all** / **Submit** flow.
  Future<bool> persistLine({
    bool showSnackOnError = true,
    bool notifyParent = true,
  }) async {
    final proj = _selectedProject ??
        _projectFromList(
          ref.read(projectsProvider).valueOrNull ?? const [],
          widget.line,
        );
    if (proj == null) {
      if (showSnackOnError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select a project for each row')),
        );
      }
      return false;
    }
    try {
      final reg = num.tryParse(_reg.text.trim()) ?? 0;
      final ot = num.tryParse(_ot.text.trim()) ?? 0;
      await ref.read(timeRepositoryProvider).updateLine(
            widget.line.id,
            TimeEntryLineInput(
              name: widget.line.name,
              dailyTimeSheetId: widget.sheetId,
              employeeId: widget.line.employeeId,
              projectId: proj.id,
              regularHours: reg,
              overtimeHours: ot,
              notes: _notes.text.trim(),
              isAbsent: _absent,
            ),
          );
      ref.invalidate(allTimeEntriesProvider);
      if (notifyParent) await widget.onChanged();
      return true;
    } catch (e) {
      if (showSnackOnError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
      return false;
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this project row?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(timeRepositoryProvider).deleteLine(widget.line.id);
      ref.invalidate(allTimeEntriesProvider);
      await widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final projectsAsync = ref.watch(projectsProvider);

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            projectsAsync.when(
              loading: () => const SizedBox(
                height: 2,
                child: LinearProgressIndicator(),
              ),
              error: (e, _) => Text(
                'Projects: $e',
                style: TextStyle(fontSize: 11, color: Colors.red.shade800),
              ),
              data: (projects) {
                final current = _selectedProject ??
                    _projectFromList(projects, l) ??
                    (projects.isNotEmpty ? projects.first : null);
                if (widget.readOnly) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.projectNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Reg ${l.regularHours} · OT ${l.overtimeHours}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (l.isAbsent)
                              const Text(
                                'Absent',
                                style: TextStyle(fontSize: 11),
                              ),
                            if (l.notes.isNotEmpty)
                              Text(
                                l.notes,
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final p =
                                  await SelectProjectDialog.pick(context);
                              if (p != null) {
                                setState(() => _selectedProject = p);
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Project',
                                isDense: true,
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                              ),
                              child: Text(
                                current == null
                                    ? 'Select…'
                                    : '${current.projectNumber} — ${current.name}',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 64,
                          child: TextField(
                            controller: _reg,
                            decoration: const InputDecoration(
                              labelText: 'Reg',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            style: const TextStyle(fontSize: 12),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 64,
                          child: TextField(
                            controller: _ot,
                            decoration: const InputDecoration(
                              labelText: 'OT',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            style: const TextStyle(fontSize: 12),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 22),
                          color: AppColors.textSecondary,
                          tooltip: 'Delete row',
                          visualDensity: VisualDensity.compact,
                          onPressed: _delete,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 32,
                          child: Checkbox(
                            value: _absent,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            onChanged: (v) =>
                                setState(() => _absent = v ?? false),
                          ),
                        ),
                        const Text('Absent', style: TextStyle(fontSize: 12)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _notes,
                            decoration: const InputDecoration(
                              labelText: 'Notes',
                              isDense: true,
                              hintText: 'Optional',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
