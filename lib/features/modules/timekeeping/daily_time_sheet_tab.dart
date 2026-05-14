import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/daily_time_sheets_repository.dart';
import '../../../data/time_repository.dart';
import '../../../models/daily_time_sheet.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';
import '../../../models/project.dart';
import '../../../models/time_entry_line.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/projects_provider.dart';
import '../../project/widgets/data_card.dart';
import '../../project/widgets/empty_state.dart';
import 'field_sign_in_support.dart';
import 'time_sheet_editor_page.dart';

final dailyTimeSheetsRecentProvider =
    FutureProvider.autoDispose<List<DailyTimeSheet>>((ref) {
  return ref.watch(dailyTimeSheetsRepositoryProvider).fetchRecent(limit: 50);
});

/// Foreman / office entry point for Baserow 765 + 766.
class DailyTimeSheetTab extends ConsumerStatefulWidget {
  const DailyTimeSheetTab({super.key});

  @override
  ConsumerState<DailyTimeSheetTab> createState() => _DailyTimeSheetTabState();
}

class _DailyTimeSheetTabState extends ConsumerState<DailyTimeSheetTab> {
  late DateTime _date;
  Employee? _foreman;
  var _busy = false;
  var _userPickedForeman = false;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now();
  }

  String get _ymd =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  List<Employee> _eligibleForemen(List<Employee> all) {
    return all
        .where((e) =>
            e.active && AppConstants.isDailyTimeSheetForemanRole(e.role))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  void _tryDefaultForeman(List<Employee> allEmps, List<FieldSignIn> signs) {
    if (!mounted || _userPickedForeman || _foreman != null) return;
    final eligible = _eligibleForemen(allEmps);
    if (eligible.isEmpty) return;

    final active = activeSignInByEmployee(signs);
    final onSite = eligible.where((e) => active.containsKey(e.id)).toList()
      ..sort(compareEmployeesSignInSort);
    if (onSite.isNotEmpty) {
      setState(() => _foreman = onSite.first);
      return;
    }

    final signedIds = signs.map((s) => s.employeeId).toSet();
    final signed = eligible.where((e) => signedIds.contains(e.id)).toList()
      ..sort(compareEmployeesSignInSort);
    if (signed.isNotEmpty) {
      setState(() => _foreman = signed.first);
    }
  }

  Future<Project?> _pickDefaultProject() async {
    final ps = await ref.read(projectsProvider.future);
    if (ps.isEmpty) return null;
    bool looksActive(Project p) {
      final s = p.status.toLowerCase();
      return s.contains('active') && !s.contains('hold');
    }

    final active = ps.where(looksActive).toList();
    final pool = active.isNotEmpty ? active : List<Project>.from(ps);
    pool.sort((a, b) => a.projectNumber.compareTo(b.projectNumber));
    return pool.first;
  }

  Future<void> _seedLinesFromSignIns(DailyTimeSheet sheet) async {
    final signs = await ref.read(signInsForDateProvider(_ymd).future);
    if (signs.isEmpty) return;

    final employees = await ref.read(allEmployeesProvider.future);
    final byId = {for (final e in employees) e.id: e};
    final ids = signs.map((s) => s.employeeId).toSet().toList();
    ids.sort((a, b) {
      final ea = byId[a];
      final eb = byId[b];
      if (ea != null && eb != null) {
        return compareEmployeesSignInSort(ea, eb);
      }
      return a.compareTo(b);
    });

    final proj = await _pickDefaultProject();
    if (proj == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No projects loaded — add time lines manually (one per employee × job).',
            ),
          ),
        );
      }
      return;
    }

    final timeRepo = ref.read(timeRepositoryProvider);
    for (final eid in ids) {
      final e = byId[eid];
      if (e == null || !e.active) continue;
      final short = e.firstName.trim().isNotEmpty
          ? e.firstName.trim()
          : (e.name.split(' ').isNotEmpty ? e.name.split(' ').first : e.name);
      await timeRepo.createLine(
        TimeEntryLineInput(
          name: '$short · ${proj.projectNumber}',
          dailyTimeSheetId: sheet.id,
          employeeId: eid,
          projectId: proj.id,
        ),
      );
    }
    ref.invalidate(allTimeEntriesProvider);
  }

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
        _foreman = null;
        _userPickedForeman = false;
      });
    }
  }

  Future<void> _openOrCreate() async {
    if (_foreman == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select who is submitting this sheet')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(dailyTimeSheetsRepositoryProvider);
      var sheet = await repo.findSheet(date: _ymd, foremanId: _foreman!.id);
      final created = sheet == null;
      sheet ??= await repo.create(
        DailyTimeSheetInput(date: _ymd, foremanId: _foreman!.id),
      );
      if (created) {
        await _seedLinesFromSignIns(sheet);
      }
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => TimeSheetEditorPage(sheet: sheet!),
        ),
      );
      ref.invalidate(dailyTimeSheetsRecentProvider);
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final empsAsync = ref.watch(allEmployeesProvider);
    final signsAsync = ref.watch(signInsForDateProvider(_ymd));

    return empsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allEmployeesProvider),
      ),
      data: (emps) {
        return signsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ErrorCard(
              error: e,
              onRetry: () => ref.invalidate(signInsForDateProvider(_ymd)),
            ),
          ),
          data: (signs) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _tryDefaultForeman(emps, signs);
            });

            final eligible = _eligibleForemen(emps);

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
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final row = Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'WORK DATE',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                          alpha: 0.75),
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
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      height: 1.1,
                                    ),
                                  ),
                                  Text(
                                    _ymd,
                                    style: TextStyle(
                                      color: Colors.white
                                          .withValues(alpha: 0.85),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              onPressed: _pickDate,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Change date'),
                            ),
                          ],
                        );
                        if (c.maxWidth < 400) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...[
                                Text(
                                  'WORK DATE',
                                  style: TextStyle(
                                    color: Colors.white.withValues(
                                        alpha: 0.75),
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
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                                Text(
                                  _ymd,
                                  style: TextStyle(
                                    color: Colors.white
                                        .withValues(alpha: 0.85),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                FilledButton(
                                  onPressed: _pickDate,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.accent,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Change date'),
                                ),
                              ],
                            ],
                          );
                        }
                        return row;
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  DataCard(
                    title: 'Daily time sheet (765 + 766)',
                    icon: Icons.assignment_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Each row is one person on one job (add more rows for split hours / multiple projects). '
                          'New sheets copy everyone who signed in today, in role + last-name order, with one starter line each — adjust jobs and hours below. '
                          'Regular / OT, absent, and notes are on each line.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<Employee>(
                          value: _foreman != null && eligible.contains(_foreman)
                              ? _foreman
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Submitted by (foreman / PM / office)',
                            isDense: true,
                          ),
                          items: [
                            for (final e in eligible)
                              DropdownMenuItem(
                                value: e,
                                child: Text(
                                  '${e.name} (${e.role})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            _foreman = v;
                            _userPickedForeman = true;
                          }),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _busy ? null : _openOrCreate,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.open_in_new, size: 18),
                          label: const Text('Open / create sheet'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Recent sheets (all submitters)',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ref.watch(dailyTimeSheetsRecentProvider).when(
                        loading: () => const CircularProgressIndicator(),
                        error: (e, _) => Text('$e'),
                        data: (sheets) {
                          final recent = sheets.take(25).toList();
                          if (recent.isEmpty) {
                            return const Text('No sheets loaded yet.');
                          }
                          return Column(
                            children: [
                              for (final s in recent)
                                ListTile(
                                  title: Text(
                                    '${s.date} · ${s.foremanName} · ${s.status}',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () async {
                                    await Navigator.push<void>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            TimeSheetEditorPage(sheet: s),
                                      ),
                                    );
                                    ref.invalidate(
                                        dailyTimeSheetsRecentProvider);
                                  },
                                ),
                            ],
                          );
                        },
                      ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
