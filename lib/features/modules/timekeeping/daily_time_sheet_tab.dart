import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/daily_time_sheets_repository.dart';
import '../../../data/time_repository.dart';
import '../../../models/daily_time_sheet.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/cross_project_providers.dart';
import '../../project/widgets/data_card.dart';
import '../../project/widgets/empty_state.dart';
import 'field_sign_in_support.dart';
import 'timesheet_grid_page.dart';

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
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now();
  }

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
      setState(() => _date = d);
    }
  }

  Widget _recentTile(DailyTimeSheet s) {
    final isDraft = s.status.trim().toLowerCase() == 'draft';
    final color = isDraft ? AppColors.statusPending : AppColors.statusActive;
    return ListTile(
      leading: Icon(
        isDraft ? Icons.edit_note : Icons.check_circle,
        color: color,
      ),
      title: Text('${s.date} · ${s.foremanName}'),
      subtitle: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              isDraft ? 'Draft' : s.status,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDraft)
            IconButton(
              icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
              tooltip: 'Delete draft',
              onPressed: _busy ? null : () => _deleteDraft(s),
            ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () => _openSheet(
        s,
        date: s.date,
        foremanName: s.foremanName,
        foremanId: s.foremanId,
      ),
    );
  }

  Future<void> _deleteDraft(DailyTimeSheet s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete draft sheet?'),
        content: Text(
          'This permanently deletes the ${s.date} draft for ${s.foremanName} '
          'and all of its time lines. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final timeRepo = ref.read(timeRepositoryProvider);
      final lines = await timeRepo.fetchByDailyTimeSheet(s.id);
      for (final l in lines) {
        await timeRepo.deleteLine(l.id);
      }
      await ref.read(dailyTimeSheetsRepositoryProvider).deleteSheet(s.id);
      ref.invalidate(allTimeEntriesProvider);
      ref.invalidate(dailyTimeSheetsRecentProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draft deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSheet(
    DailyTimeSheet? sheet, {
    required String date,
    required String foremanName,
    required int foremanId,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TimesheetGridPage(
          sheet: sheet,
          date: date,
          foremanId: foremanId,
          foremanName: foremanName,
        ),
      ),
    );
    ref.invalidate(dailyTimeSheetsRecentProvider);
    if (mounted) setState(() {});
  }

  Future<void> _openOrCreate() async {
    final auth = ref.read(authNotifierProvider);
    final foremanId = auth.employeeId ?? 0;
    final foremanName = auth.employeeName;
    if (foremanId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your login isn\'t linked to an employee record — ask the office to link it before submitting time.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(dailyTimeSheetsRepositoryProvider);
      final existing = await repo.findSheet(date: _ymd, foremanId: foremanId);

      // Already-submitted guard.
      if (existing != null &&
          existing.status.trim().toLowerCase() == 'submitted') {
        if (!mounted) return;
        final view = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Already submitted'),
            content: Text(
              'A timesheet for $_ymd has already been submitted. '
              'You can view it, but it can no longer be edited.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('View'),
              ),
            ],
          ),
        );
        if (view == true) {
          await _openSheet(
            existing,
            date: existing.date,
            foremanName: existing.foremanName,
            foremanId: foremanId,
          );
        }
        return;
      }

      // Existing draft → just reopen it.
      if (existing != null) {
        await _openSheet(
          existing,
          date: existing.date,
          foremanName: existing.foremanName,
          foremanId: foremanId,
        );
        return;
      }

      // New sheet: warn if anyone is still clocked in for the day.
      final signs = await ref.read(signInsForDateProvider(_ymd).future);
      final open = signs
          .where((s) => !s.isAbsent && s.signedOutAt.trim().isEmpty)
          .toList();
      if (open.isNotEmpty) {
        if (!mounted) return;
        final names = open.map((s) => s.employeeName).take(8).join(', ');
        final extra = open.length > 8 ? ' and ${open.length - 8} more' : '';
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('People still clocked in'),
            content: Text(
              '${open.length} ${open.length == 1 ? 'person is' : 'people are'} '
              'not signed out yet:\n\n$names$extra\n\n'
              'Their hours will default to 0 until they clock out. '
              'Create the timesheet anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
        if (go != true) return;
      }

      if (!mounted) return;
      await _openSheet(
        null,
        date: _ymd,
        foremanName: foremanName,
        foremanId: foremanId,
      );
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
          data: (_) {
            final auth = ref.watch(authNotifierProvider);
            final hasEmployee = (auth.employeeId ?? 0) > 0;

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
                        InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Submitted by',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.person, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  hasEmployee
                                      ? auth.employeeName
                                      : 'Login not linked to an employee',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: hasEmployee
                                        ? null
                                        : Colors.red.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!hasEmployee) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Ask the office to link your login to an employee record before submitting time.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _busy || !hasEmployee ? null : _openOrCreate,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.open_in_new, size: 18),
                          label: const Text('Open / create grid'),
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
                              for (final s in recent) _recentTile(s),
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
