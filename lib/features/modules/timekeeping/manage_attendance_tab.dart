import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/baserow_datetime.dart';
import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/sign_ins_repository.dart';
import '../../../data/time_audit_repository.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';
import '../../../models/time_audit_log.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/cross_project_providers.dart';
import '../../project/widgets/data_card.dart';
import 'field_sign_in_support.dart';
import 'time_audit_helpers.dart';

/// One editable attendance row backed by an optional existing 788 record.
class _AttDraft {
  _AttDraft({required this.employee, this.existing});

  final Employee employee;
  FieldSignIn? existing;
  TimeOfDay? inTime;
  TimeOfDay? outTime;
  bool absent = false;
  bool dirty = false;
  /// When true, the existing 788 record is deleted on save (mistake cleanup).
  bool cleared = false;
}

/// Foreman bulk-entry grid: set sign-in / sign-out / absent for the whole crew
/// on a chosen date (fallback for when the kiosk is unavailable).
class ManageAttendanceTab extends ConsumerStatefulWidget {
  const ManageAttendanceTab({super.key});

  @override
  ConsumerState<ManageAttendanceTab> createState() =>
      _ManageAttendanceTabState();
}

class _ManageAttendanceTabState extends ConsumerState<ManageAttendanceTab> {
  DateTime _date = DateTime.now();
  bool _busy = false;
  String _syncedSig = '';
  final Map<int, _AttDraft> _drafts = {};

  String get _ymd =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (d != null) {
      setState(() {
        _date = d;
        _syncedSig = '';
      });
    }
  }

  /// Snaps a time to the nearest [AppConstants.timeIncrementMinutes] (15 min).
  TimeOfDay _roundToIncrement(TimeOfDay t) {
    const step = AppConstants.timeIncrementMinutes;
    final total = t.hour * 60 + t.minute;
    final rounded = ((total / step).round() * step) % (24 * 60);
    return TimeOfDay(hour: rounded ~/ 60, minute: rounded % 60);
  }

  TimeOfDay? _todFromIso(String iso) {
    final d = parseBaserowStoredDateTime(iso)?.toLocal();
    return d == null ? null : TimeOfDay.fromDateTime(d);
  }

  String _isoFor(TimeOfDay t) => baserowClockEventUtcIso(
        DateTime(_date.year, _date.month, _date.day, t.hour, t.minute),
      );

  /// Rebuilds drafts from freshly loaded employees/sign-ins (idempotent).
  void _syncDrafts(List<Employee> employees, List<FieldSignIn> signs) {
    final byEmp = <int, FieldSignIn>{};
    for (final s in signs) {
      final cur = byEmp[s.employeeId];
      if (cur == null || s.id > cur.id) byEmp[s.employeeId] = s;
    }
    final sig = '$_ymd|'
        '${signs.map((s) => '${s.id}:${s.signedInAt}:${s.signedOutAt}:${s.isAbsent}').join(',')}';
    if (sig == _syncedSig) return;

    _drafts.clear();
    final active = employees.where((e) => e.active).toList()
      ..sort(compareEmployeesByLastName);
    for (final e in active) {
      final existing = byEmp[e.id];
      final d = _AttDraft(employee: e, existing: existing);
      if (existing != null) {
        d.absent = existing.isAbsent;
        d.inTime = _todFromIso(existing.signedInAt);
        d.outTime = existing.signedOutAt.trim().isEmpty
            ? null
            : _todFromIso(existing.signedOutAt);
      }
      _drafts[e.id] = d;
    }
    _syncedSig = sig;
  }

  Future<void> _persist(
    _AttDraft d,
    SignInsRepository repo,
    TimeAuditRepository auditRepo,
    int actorId,
  ) async {
    final existing = d.existing;
    final rec = actorId > 0 ? actorId : null;

    Future<void> audit(TimeAuditLogInput input) async {
      try {
        await auditRepo.append(input);
      } catch (_) {}
    }

    if (d.cleared) {
      if (existing != null) {
        await repo.deleteRow(existing.id);
        await audit(signInAuditInput(
          actorId: actorId > 0 ? actorId : d.employee.id,
          action: TimeAuditAction.delete,
          row: existing,
          summaryOverride: 'Attendance cleared for ${d.employee.name}',
        ));
      }
      return;
    }

    if (d.absent) {
      if (existing != null) {
        final before = existing.auditSnapshot();
        final updated = await repo.updatePartial(
          rowId: existing.id,
          body: {AppConstants.field788Absent: true},
        );
        await audit(signInAuditInput(
          actorId: actorId > 0 ? actorId : d.employee.id,
          action: TimeAuditAction.correct,
          row: updated,
          beforeSnapshot: before,
          summaryOverride: 'Marked ${d.employee.name} absent',
        ));
      } else {
        final created = await repo.create(
          FieldSignInInput(
            employeeId: d.employee.id,
            date: _ymd,
            signedInAtIso: '',
            absent: true,
            recordedById: rec,
            source: SignInSource.foreman,
          ),
          includeSignInTime: false,
        );
        await audit(signInAuditInput(
          actorId: actorId > 0 ? actorId : d.employee.id,
          action: TimeAuditAction.create,
          row: created,
          summaryOverride: 'Marked ${d.employee.name} absent',
        ));
      }
      return;
    }

    final inT = d.inTime;
    if (inT == null && existing == null) return;

    if (existing == null) {
      final created = await repo.create(FieldSignInInput(
        employeeId: d.employee.id,
        date: _ymd,
        signedInAtIso: _isoFor(inT!),
        signedOutAtIso: d.outTime == null ? null : _isoFor(d.outTime!),
        absent: false,
        recordedById: rec,
        source: SignInSource.foreman,
      ));
      await audit(signInAuditInput(
        actorId: actorId > 0 ? actorId : d.employee.id,
        action: TimeAuditAction.create,
        row: created,
      ));
      return;
    }

    final before = existing.auditSnapshot();
    final inIso = inT != null ? _isoFor(inT) : existing.signedInAt;
    if (inIso.trim().isEmpty) {
      final updated = await repo.updatePartial(
        rowId: existing.id,
        body: {AppConstants.field788Absent: false},
      );
      await audit(signInAuditInput(
        actorId: actorId > 0 ? actorId : d.employee.id,
        action: TimeAuditAction.correct,
        row: updated,
        beforeSnapshot: before,
      ));
      return;
    }
    final updated = await repo.correctSignIn(
      rowId: existing.id,
      input: FieldSignInInput(
        employeeId: d.employee.id,
        date: _ymd,
        signedInAtIso: inIso,
        signedOutAtIso: d.outTime != null
            ? _isoFor(d.outTime!)
            : (existing.signedOutAt.trim().isEmpty
                ? null
                : existing.signedOutAt),
        absent: false,
        recordedById: rec,
        source: SignInSource.foreman,
      ),
    );
    await audit(signInAuditInput(
      actorId: actorId > 0 ? actorId : d.employee.id,
      action: TimeAuditAction.correct,
      row: updated,
      beforeSnapshot: before,
    ));
  }

  void _setCleared(_AttDraft d, bool value) {
    setState(() {
      d.cleared = value;
      if (value) {
        d.absent = false;
        d.inTime = null;
        d.outTime = null;
        d.dirty = true;
      } else {
        final existing = d.existing;
        if (existing != null) {
          d.absent = existing.isAbsent;
          d.inTime = _todFromIso(existing.signedInAt);
          d.outTime = existing.signedOutAt.trim().isEmpty
              ? null
              : _todFromIso(existing.signedOutAt);
        }
        d.dirty = false;
      }
    });
  }

  Future<void> _clearAll() async {
    final withEntries =
        _drafts.values.where((d) => d.existing != null && !d.cleared).toList();
    if (withEntries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No saved entries to clear.')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear attendance sheet?'),
        content: Text(
          'This marks all ${withEntries.length} saved entry(ies) for deletion. '
          'They are removed when you press Save all.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mark all for deletion'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      for (final d in withEntries) {
        d.cleared = true;
        d.absent = false;
        d.inTime = null;
        d.outTime = null;
        d.dirty = true;
      }
    });
  }

  Future<void> _saveAll() async {
    final dirty = _drafts.values.where((d) => d.dirty).toList();
    if (dirty.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No changes to save.')),
      );
      return;
    }
    setState(() => _busy = true);
    final repo = ref.read(signInsRepositoryProvider);
    final auditRepo = ref.read(timeAuditRepositoryProvider);
    final actorId = ref.read(authNotifierProvider).employeeId ?? 0;
    var ok = 0;
    final errors = <String>[];
    for (final d in dirty) {
      try {
        await _persist(d, repo, auditRepo, actorId);
        ok++;
      } catch (e) {
        errors.add('${d.employee.name}: $e');
      }
    }
    _syncedSig = '';
    ref.invalidate(signInsForDateProvider(_ymd));
    if (mounted) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errors.isEmpty
              ? 'Saved $ok record(s).'
              : 'Saved $ok, ${errors.length} failed: ${errors.first}'),
          backgroundColor: errors.isEmpty ? null : Colors.red.shade800,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final empsAsync = ref.watch(allEmployeesProvider);
    final signsAsync = ref.watch(signInsForDateProvider(_ymd));

    return empsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (employees) => signsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (signs) {
          _syncDrafts(employees, signs);
          final drafts = _drafts.values.toList();
          final dirtyCount = drafts.where((d) => d.dirty).length;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DataCard(
                  title: 'Bulk attendance',
                  icon: Icons.edit_calendar_outlined,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text(DateFormat.yMMMd().format(_date)),
                      ),
                      FilledButton.icon(
                        onPressed: _busy || dirtyCount == 0 ? null : _saveAll,
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.save, size: 18),
                        label: Text(dirtyCount == 0
                            ? 'Save all'
                            : 'Save all ($dirtyCount)'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _clearAll,
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('Clear sheet'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                        ),
                      ),
                      const Text(
                        'Enter the crew\'s in/out times or mark absent, then save. '
                        'Use clear to delete a mistaken entry on save.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (drafts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No active employees.'),
                  )
                else
                  ...drafts.map(_buildRow),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRow(_AttDraft d) {
    if (d.cleared) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red.shade700, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                d.employee.name,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.lineThrough,
                  color: Colors.red.shade700,
                ),
              ),
            ),
            Text(
              'Will be deleted on save',
              style: TextStyle(fontSize: 12, color: Colors.red.shade700),
            ),
            TextButton(
              onPressed: _busy ? null : () => _setCleared(d, false),
              child: const Text('Undo'),
            ),
          ],
        ),
      );
    }
    final disabled = _busy || d.absent;
    String timeLabel(TimeOfDay? t) =>
        t == null ? '—' : t.format(context);

    Future<void> pick(bool isIn) async {
      final t = await showTimePicker(
        context: context,
        initialTime: (isIn ? d.inTime : d.outTime) ??
            (isIn
                ? const TimeOfDay(hour: 7, minute: 0)
                : const TimeOfDay(hour: 15, minute: 30)),
      );
      if (t != null) {
        final snapped = _roundToIncrement(t);
        setState(() {
          if (isIn) {
            d.inTime = snapped;
          } else {
            d.outTime = snapped;
          }
          d.dirty = true;
        });
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: d.dirty
            ? AppColors.statusActive.withValues(alpha: 0.08)
            : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: d.dirty
              ? AppColors.statusActive.withValues(alpha: 0.4)
              : Colors.black12,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              d.employee.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 2,
            child: _TimeButton(
              label: 'In',
              value: timeLabel(d.inTime),
              onTap: disabled ? null : () => pick(true),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 2,
            child: _TimeButton(
              label: 'Out',
              value: timeLabel(d.outTime),
              onTap: disabled ? null : () => pick(false),
            ),
          ),
          const SizedBox(width: 4),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Absent', style: TextStyle(fontSize: 11)),
              Checkbox(
                value: d.absent,
                onChanged: _busy
                    ? null
                    : (v) => setState(() {
                          d.absent = v ?? false;
                          d.dirty = true;
                        }),
              ),
            ],
          ),
          IconButton(
            icon: Icon(Icons.backspace_outlined,
                size: 18, color: Colors.red.shade400),
            tooltip: d.existing != null
                ? 'Clear (deletes saved entry on save)'
                : 'Clear row',
            onPressed: _busy ? null : () => _setCleared(d, true),
          ),
        ],
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
