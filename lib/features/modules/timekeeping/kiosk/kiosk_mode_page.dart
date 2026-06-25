import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/baserow_datetime.dart';
import '../../../../core/constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/attestation_questions_repository.dart';
import '../../../../data/sign_ins_repository.dart';
import '../../../../data/time_audit_repository.dart';
import '../../../../models/employee.dart';
import '../../../../models/field_sign_in.dart';
import '../../../../models/time_attestation_question.dart';
import '../../../../models/time_audit_log.dart';
import '../../../../state/auth_session_notifier.dart';
import '../../../../state/cross_project_providers.dart';
import '../../../../state/kiosk_mode_provider.dart';
import '../field_sign_in_live_clock.dart';
import '../field_sign_in_signature_dialog.dart';
import '../field_sign_in_support.dart';
import '../time_audit_helpers.dart';
import '../timekeeping_helpers.dart';
import 'kiosk_attestation_form.dart';
import 'kiosk_employee_picker.dart';
import 'kiosk_foreman_pin_gate.dart';
import 'kiosk_pin_pad.dart';

enum _KioskStep { selectName, pin, attestations, success }

/// Fullscreen kiosk: select name → PIN → attestations → sign.
class KioskModePage extends ConsumerStatefulWidget {
  const KioskModePage({super.key});

  @override
  ConsumerState<KioskModePage> createState() => _KioskModePageState();
}

class _KioskModePageState extends ConsumerState<KioskModePage> {
  _KioskStep _step = _KioskStep.selectName;
  String _pin = '';
  String? _pinError;
  Employee? _employee;
  FieldSignIn? _openSignIn;
  bool _clockingIn = true;
  Map<int, bool> _attestationAnswers = {};
  List<TimeAttestationQuestion> _questions = const [];
  var _submitting = false;
  var _successSaving = false;
  String _successMessage = '';
  Timer? _resetTimer;
  var _failedPinAttempts = 0;

  String get _ymd {
    final stored = ref.read(kioskModeProvider).workDateYmd.trim();
    if (stored.length == 10) return stored;
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ymd = ref.read(kioskModeProvider).workDateYmd;
      if (ymd.isEmpty) {
        ref.read(kioskModeProvider.notifier).setWorkDate(_ymd);
      }
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _resetToStart() {
    _resetTimer?.cancel();
    setState(() {
      _step = _KioskStep.selectName;
      _pin = '';
      _pinError = null;
      _employee = null;
      _openSignIn = null;
      _attestationAnswers = {};
      _questions = const [];
      _successMessage = '';
      _failedPinAttempts = 0;
      _successSaving = false;
    });
  }

  void _scheduleReset() {
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) _resetToStart();
    });
  }

  Future<void> _onEmployeeSelected(
    Employee emp,
    List<FieldSignIn> signs,
  ) async {
    final open = activeSignInByEmployee(signs)[emp.id];
    if (open == null) {
      final completed = signs.any((s) =>
          s.employeeId == emp.id &&
          !s.isAbsent &&
          s.signedOutAt.trim().isNotEmpty);
      if (completed) {
        final again = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('${emp.name} already clocked out'),
            content: const Text(
              'This person already has a completed sign-in for today. '
              'Clock in again (a second shift)?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Clock in again'),
              ),
            ],
          ),
        );
        if (again != true) {
          _resetToStart();
          return;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _employee = emp;
      _pin = '';
      _pinError = null;
      _failedPinAttempts = 0;
      _openSignIn = open;
      _clockingIn = _openSignIn == null;
      _step = _KioskStep.pin;
    });
  }

  Future<void> _onEmployeePinComplete() async {
    final emp = _employee;
    if (emp == null) return;

    if (_failedPinAttempts >= 5) {
      setState(() => _pinError = 'Too many attempts — ask your foreman.');
      return;
    }

    if (!employeePinMatches(emp, _pin)) {
      setState(() {
        _failedPinAttempts++;
        _pinError = 'Incorrect PIN. Try again.';
        _pin = '';
      });
      return;
    }

    await _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    final repo = ref.read(attestationQuestionsRepositoryProvider);
    final qs = _clockingIn
        ? await repo.fetchForSignIn()
        : await repo.fetchForSignOut();
    if (!mounted) return;
    setState(() {
      _questions = qs;
      _attestationAnswers = {for (final q in qs) q.id: false};
      _step = _KioskStep.attestations;
      _pinError = null;
    });
  }

  Widget _buildTimeVerificationCard() {
    final inAt = parseBaserowStoredDateTime(_openSignIn!.signedInAt)?.toLocal();
    final inLabel = inAt != null ? DateFormat.jm().format(inAt) : '—';
    final outLabel = DateFormat.jm().format(DateTime.now());
    Widget row(String label, String value, IconData icon, Color color) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.navy.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Verify your times',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          row('Clocked in', inLabel, Icons.login, AppColors.statusActive),
          row('Clocking out', outLabel, Icons.logout, AppColors.navy),
        ],
      ),
    );
  }

  Future<void> _submitClockEvent() async {
    if (_employee == null || _submitting) return;
    if (!attestationsPassRequired(_questions, _attestationAnswers)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all required items')),
      );
      return;
    }

    final attJson = encodeAttestations(_attestationAnswers);
    final actorId = ref.read(authNotifierProvider).employeeId ?? 0;

    // Signature is captured at clock-out (after the worker verifies their
    // clock-in and clock-out times), not at clock-in.
    String? signOutSignature;
    if (!_clockingIn && AppConstants.field788SendSignature) {
      signOutSignature = await showFieldSignInSignatureDialog(
        context,
        title: 'Sign to clock out',
        prompt: 'Confirm the times above are correct, then sign.',
      );
      if (!mounted || signOutSignature == null) return;
    }

    final when = DateTime.now();
    final nowIso = baserowClockEventUtcIso(when);
    final timeLabel = DateFormat.jm().format(when);
    final name = _employee!.name;

    setState(() {
      _submitting = true;
      _successSaving = true;
      _step = _KioskStep.success;
      _successMessage = 'Thanks, $name';
    });

    try {
      final repo = ref.read(signInsRepositoryProvider);
      final auditRepo = ref.read(timeAuditRepositoryProvider);

      if (_clockingIn) {
        final created = await repo.create(
          FieldSignInInput(
            employeeId: _employee!.id,
            date: _ymd,
            signedInAtIso: nowIso,
            recordedById: actorId > 0 ? actorId : null,
            signInAttestationsJson: attJson,
            source: SignInSource.kiosk,
          ),
        );
        try {
          await auditRepo.append(
            signInAuditInput(
              actorId: actorId > 0 ? actorId : _employee!.id,
              action: TimeAuditAction.create,
              row: created,
            ),
          );
        } catch (_) {}
        if (mounted) {
          setState(() {
            _successMessage = 'Thanks, $name — Clocked in $timeLabel';
            _successSaving = false;
          });
        }
      } else {
        final rowId = _openSignIn!.id;
        final before = _openSignIn!.auditSnapshot();
        final updated = await repo.updateSignOut(
          rowId: rowId,
          signedOutAtIso: nowIso,
          signOutAttestationsJson: attJson,
          signOutSignatureBase64: signOutSignature,
          recordedById: actorId > 0 ? actorId : null,
          source: SignInSource.kiosk,
        );
        try {
          await auditRepo.append(
            signInAuditInput(
              actorId: actorId > 0 ? actorId : _employee!.id,
              action: TimeAuditAction.update,
              row: updated,
              beforeSnapshot: before,
            ),
          );
        } catch (_) {}
        if (mounted) {
          setState(() {
            _successMessage = 'Thanks, $name — Clocked out $timeLabel';
            _successSaving = false;
          });
        }
      }
      ref.invalidate(signInsForDateProvider(_ymd));
      _scheduleReset();
    } catch (e) {
      if (mounted) {
        setState(() {
          _step = _KioskStep.attestations;
          _successSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _exitKiosk(List<Employee> employees) async {
    final auth = ref.read(authNotifierProvider);
    final ok = await showForemanPinGate(
      context,
      employees: employees,
      title: 'Exit kiosk mode',
      subtitle: 'Foreman PIN required to leave kiosk mode.',
      preferredActorId: auth.employeeId,
    );
    if (ok && mounted) {
      await ref.read(kioskModeProvider.notifier).exit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final empsAsync = ref.watch(allEmployeesProvider);
    final signsAsync = ref.watch(signInsForDateProvider(_ymd));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: empsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (employees) {
            return signsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (signs) => _buildBody(context, employees, signs),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<Employee> employees,
    List<FieldSignIn> signs,
  ) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: AppColors.navy,
          child: LayoutBuilder(
            builder: (context, c) {
              final exitButton = OutlinedButton.icon(
                onPressed: () => _exitKiosk(employees),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.logout, size: 18),
                label: Text(c.maxWidth < 420 ? 'Exit' : 'Foreman exit'),
              );
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstants.companyName,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 11,
                      letterSpacing: 1.1,
                    ),
                  ),
                  Text(
                    'Time Clock · $_ymd',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
              const clock = FieldSignInLiveClock();
              if (c.maxWidth < 420) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: title),
                        clock,
                      ],
                    ),
                    const SizedBox(height: 10),
                    exitButton,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: title),
                  clock,
                  const SizedBox(width: 16),
                  exitButton,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _buildStep(context, employees, signs),
              ),
            ),
          ),
        ),
        if (_step == _KioskStep.selectName)
          _ActivityLog(signs: signs, employees: employees),
      ],
    );
  }

  Widget _buildStep(
    BuildContext context,
    List<Employee> employees,
    List<FieldSignIn> signs,
  ) {
    switch (_step) {
      case _KioskStep.selectName:
        return KioskEmployeePicker(
          employees: employees,
          signInsToday: signs,
          onSelect: (emp) => _onEmployeeSelected(emp, signs),
        );
      case _KioskStep.pin:
        final name = _employee?.name ?? '';
        return Column(
          children: [
            Text(
              name,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _clockingIn ? 'Enter your PIN to clock in' : 'Enter your PIN to clock out',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            KioskPinPad(
              pin: _pin,
              title: 'Your PIN',
              errorText: _pinError,
              onDigit: (d) {
                if (_pin.length >= 4) return;
                final next = _pin + d;
                setState(() {
                  _pin = next;
                  _pinError = null;
                });
                if (next.length == 4) _onEmployeePinComplete();
              },
              onBackspace: () {
                if (_pin.isEmpty) return;
                setState(() => _pin = _pin.substring(0, _pin.length - 1));
              },
              onClear: () => setState(() {
                _pin = '';
                _pinError = null;
              }),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _resetToStart,
              child: const Text('Back to name list'),
            ),
          ],
        );
      case _KioskStep.attestations:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _employee?.name ?? '',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            Text(
              _clockingIn ? 'Clock in' : 'Clock out',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            if (!_clockingIn && _openSignIn != null) ...[
              const SizedBox(height: 16),
              _buildTimeVerificationCard(),
            ],
            const SizedBox(height: 16),
            KioskAttestationForm(
              questions: _questions,
              initialAnswers: _attestationAnswers,
              onChanged: (m) => setState(() => _attestationAnswers = m),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submitClockEvent,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_clockingIn ? 'Sign in & confirm' : 'Clock out'),
            ),
            TextButton(onPressed: _resetToStart, child: const Text('Cancel')),
          ],
        );
      case _KioskStep.success:
        return Column(
          children: [
            if (_successSaving) ...[
              const SizedBox(
                width: 56,
                height: 56,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 20),
              Text(
                _successMessage,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _clockingIn ? 'Saving sign-in…' : 'Saving clock-out…',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ] else ...[
              Icon(Icons.check_circle, size: 72, color: AppColors.statusActive),
              const SizedBox(height: 16),
              Text(
                _successMessage,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        );
    }
  }
}

String _formatActivityTime(FieldSignIn s) {
  final raw = s.isClockedIn ? s.signedInAt : s.signedOutAt;
  if (raw.trim().isEmpty) return '—';
  final dt = parseBaserowStoredDateTime(raw)?.toLocal();
  if (dt == null) return '—';
  return DateFormat.jm().format(dt);
}

class _ActivityLog extends StatelessWidget {
  const _ActivityLog({required this.signs, required this.employees});

  final List<FieldSignIn> signs;
  final List<Employee> employees;

  @override
  Widget build(BuildContext context) {
    if (signs.isEmpty) return const SizedBox.shrink();
    final byId = {for (final e in employees) e.id: e};
    final sorted = sortedSignInsForSheet(signs, byId).reversed.take(8);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: Colors.grey.shade100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Today's activity",
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 4),
          for (final s in sorted)
            Text(
              '${s.employeeName} · '
              '${_formatActivityTime(s)} · '
              '${s.isClockedIn ? 'In' : 'Out'}',
              style: const TextStyle(fontSize: 11),
            ),
        ],
      ),
    );
  }
}
