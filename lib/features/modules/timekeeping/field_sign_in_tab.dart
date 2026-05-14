import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/baserow_datetime.dart';
import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/sign_ins_repository.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';
import '../../../state/cross_project_providers.dart';
import '../../project/widgets/data_card.dart';
import '../../project/widgets/empty_state.dart';
import 'field_sign_in_live_clock.dart';
import 'field_sign_in_signature_dialog.dart';
import 'field_sign_in_sheet_view.dart';
import 'field_sign_in_support.dart';

class FieldSignInTab extends ConsumerStatefulWidget {
  const FieldSignInTab({super.key});

  @override
  ConsumerState<FieldSignInTab> createState() => _FieldSignInTabState();
}

class _FieldSignInTabState extends ConsumerState<FieldSignInTab> {
  late DateTime _workDate;
  String _filter = '';
  var _submitting = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _workDate = DateTime.now();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String get _ymd =>
      '${_workDate.year.toString().padLeft(4, '0')}-${_workDate.month.toString().padLeft(2, '0')}-${_workDate.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _workDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _workDate = d);
  }

  Future<void> _viewSignInSheet() async {
    final signs = await ref.read(signInsForDateProvider(_ymd).future);
    final emps = await ref.read(allEmployeesProvider.future);
    if (!mounted) return;
    await showFieldSignInSheetViewer(
      context,
      workDateYmd: _ymd,
      workDate: _workDate,
      allForDay: signs,
      allEmployees: emps,
    );
  }

  Future<void> _signIn(Employee emp) async {
    if (_submitting) return;
    final signs = await ref.read(signInsForDateProvider(_ymd).future);
    if (!mounted) return;
    final active = activeSignInByEmployee(signs)[emp.id];
    if (active != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${emp.name} is already on site — clock out first.'),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    String? signatureBase64;
    if (AppConstants.field788SendSignature) {
      signatureBase64 = await showFieldSignInSignatureDialog(context);
      if (!mounted || signatureBase64 == null) return;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Clock in'),
          content: Text('Record arrival for ${emp.name} on $_ymd?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Clock in'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() => _submitting = true);
    try {
      final when = DateTime.now();
      final now = baserowClockEventUtcIso(when);
      await ref.read(signInsRepositoryProvider).create(
            FieldSignInInput(
              employeeId: emp.id,
              date: _ymd,
              signedInAtIso: now,
              signatureBase64: signatureBase64,
            ),
          );
      ref.invalidate(signInsForDateProvider(_ymd));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${emp.name} signed in at ${DateFormat.jm().format(when)}',
            ),
            backgroundColor: AppColors.statusActive,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sign-in failed: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _clockOut(FieldSignIn row, String employeeName) async {
    if (_submitting) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clock out'),
        content: Text('End shift for $employeeName?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clock out'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      final now = baserowClockEventUtcIso(DateTime.now());
      await ref.read(signInsRepositoryProvider).updateSignOut(
            rowId: row.id,
            signedOutAtIso: now,
          );
      ref.invalidate(signInsForDateProvider(_ymd));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$employeeName clocked out'),
            backgroundColor: AppColors.navy,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Clock-out failed: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _logSubtitle(FieldSignIn s, DateTime now) {
    final si = parseBaserowStoredDateTime(s.signedInAt);
    final so = parseBaserowStoredDateTime(s.signedOutAt.trim());
    final inStr = si != null ? DateFormat.jm().format(si) : s.signedInAt;
    if (s.signedOutAt.trim().isEmpty) {
      return '$inStr → on site ${formatSignInHoursWorked(s, now)}';
    }
    final outStr = so != null ? DateFormat.jm().format(so) : s.signedOutAt;
    return '$inStr – $outStr · ${formatSignInHoursWorked(s, now)}';
  }

  Widget _pinnedKioskHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(8),
      ),
      child: LayoutBuilder(
        builder: (context, bc) {
          final wide = bc.maxWidth >= 440;
          final workBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WORK DATE',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat.yMMMEd().format(_workDate),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              Text(
                _ymd,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
            ],
          );
          final top = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: workBlock),
                    const FieldSignInLiveClock(),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    workBlock,
                    const SizedBox(height: 16),
                    const FieldSignInLiveClock(),
                  ],
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              top,
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Change date'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _viewSignInSheet,
                    icon: const Icon(Icons.assignment_outlined),
                    label: const Text('View sign-in sheet'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _employeeRows(
    List<Employee> employees,
    List<FieldSignIn> signs,
    DateTime now,
  ) {
    final active = activeSignInByEmployee(signs);
    var list = employees.where((e) => e.active).toList();
    if (_filter.isNotEmpty) {
      list = list
          .where((e) => e.name.toLowerCase().contains(_filter))
          .toList();
    }
    final rows = buildSignInSectionedRows(list);
    final out = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.isHeader) {
        out.add(
          Padding(
            padding: EdgeInsets.only(
              top: i == 0 ? 0 : 14,
              bottom: 6,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border,
                  ),
                if (i > 0) const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(6),
                    border: const Border(
                      left: BorderSide(
                        color: AppColors.navy,
                        width: 4,
                      ),
                    ),
                  ),
                  child: Text(
                    signInSectionBannerTitle(row.sectionTitle!),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final emp = row.employee!;
      final onSite = active[emp.id];
      final ended = onSite == null
          ? signs
              .where(
                  (s) => s.employeeId == emp.id && s.signedOutAt.trim().isNotEmpty)
              .toList()
          : <FieldSignIn>[];
      ended.sort((a, b) => b.id.compareTo(a.id));
      final lastEnded = ended.isEmpty ? null : ended.first;

      final roleLabel = emp.role.isEmpty ? 'Role n/a' : emp.role;
      final subtitle = onSite != null
          ? 'On site ${formatSignInHoursWorked(onSite, now)}'
          : lastEnded != null
              ? 'Last shift ${formatSignInHoursWorked(lastEnded, now)}'
              : 'Not signed in';

      out.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 6,
            horizontal: 4,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: onSite != null
                    ? AppColors.statusActive
                    : AppColors.navy.withValues(alpha: 0.12),
                foregroundColor:
                    onSite != null ? Colors.white : AppColors.navy,
                child: Icon(
                  onSite != null ? Icons.how_to_reg : Icons.person_outline,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      emp.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$roleLabel · $subtitle',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 104,
                child: onSite != null
                    ? FilledButton(
                        onPressed:
                            _submitting ? null : () => _clockOut(onSite, emp.name),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                        ),
                        child: const Text(
                          'Clock out',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : FilledButton(
                        onPressed: _submitting ? null : () => _signIn(emp),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                        ),
                        child: const Text(
                          'Sign in',
                          textAlign: TextAlign.center,
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    }
    return out;
  }

  List<Widget> _employeeListBody(
    AsyncValue<List<Employee>> emAsync,
    AsyncValue<List<FieldSignIn>> todayAsync,
    DateTime now,
  ) {
    if (emAsync.isLoading) {
      return [
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }
    if (emAsync.hasError) {
      return [
        ErrorCard(
          error: emAsync.error!,
          onRetry: () => ref.invalidate(allEmployeesProvider),
        ),
      ];
    }
    final employees = emAsync.value!;
    if (todayAsync.isLoading) {
      return [
        const SizedBox(
          height: 4,
          child: LinearProgressIndicator(),
        ),
      ];
    }
    if (todayAsync.hasError) {
      return [Text('Sign-in list error: ${todayAsync.error}')];
    }
    return _employeeRows(employees, todayAsync.value!, now);
  }

  List<Widget> _activityLogBody(
    AsyncValue<List<FieldSignIn>> todayAsync,
    DateTime now,
  ) {
    if (todayAsync.isLoading || todayAsync.hasError) {
      return const [];
    }
    final list = todayAsync.value!;
    if (list.isEmpty) {
      return [
        const Text(
          'No sign-ins yet.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ];
    }
    final sorted = list.toList()
      ..sort((a, b) => a.signedInAt.compareTo(b.signedInAt));
    return [
      for (final s in sorted)
        ListTile(
          dense: true,
          title: Text(s.employeeName),
          subtitle: Text(_logSubtitle(s, now)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final emAsync = ref.watch(allEmployeesProvider);
    final todayAsync = ref.watch(signInsForDateProvider(_ymd));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: DataCard(
            title: 'Field sign-in (kiosk)',
            icon: Icons.view_list_outlined,
            child: _pinnedKioskHeader(),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              const Text(
                'Sign in uses your signature when enabled; clock out when leaving. '
                'Hours are time on site. Names are grouped by role, A-Z by last name.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Filter by name…',
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
                onChanged: (v) => setState(() => _filter = v.toLowerCase()),
              ),
              const SizedBox(height: 12),
              ..._employeeListBody(emAsync, todayAsync, now),
              const SizedBox(height: 20),
              const Text(
                'Activity log',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ..._activityLogBody(todayAsync, now),
            ],
          ),
        ),
      ],
    );
  }
}
