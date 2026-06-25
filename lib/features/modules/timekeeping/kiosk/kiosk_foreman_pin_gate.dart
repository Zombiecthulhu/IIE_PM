import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../models/employee.dart';
import '../timekeeping_helpers.dart';
import 'kiosk_pin_pad.dart';

/// Foreman must enter a 4-digit PIN to enter or exit kiosk mode.
///
/// Returns `true` when a foreman/office PIN is verified.
Future<bool> showForemanPinGate(
  BuildContext context, {
  required List<Employee> employees,
  required String title,
  String subtitle = 'Enter your foreman PIN to continue.',
  int? preferredActorId,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _ForemanPinGateDialog(
      employees: employees,
      title: title,
      subtitle: subtitle,
      preferredActorId: preferredActorId,
    ),
  );
  return result == true;
}

class _ForemanPinGateDialog extends StatefulWidget {
  const _ForemanPinGateDialog({
    required this.employees,
    required this.title,
    required this.subtitle,
    this.preferredActorId,
  });

  final List<Employee> employees;
  final String title;
  final String subtitle;
  final int? preferredActorId;

  @override
  State<_ForemanPinGateDialog> createState() => _ForemanPinGateDialogState();
}

class _ForemanPinGateDialogState extends State<_ForemanPinGateDialog> {
  String _pin = '';
  String? _error;
  var _attempts = 0;

  void _onDigit(String d) {
    if (_pin.length >= 4) return;
    final next = _pin + d;
    setState(() {
      _pin = next;
      _error = null;
    });
    if (next.length == 4) _verify(next);
  }

  void _verify(String pin) {
    if (_attempts >= 5) {
      setState(() => _error = 'Too many attempts.');
      return;
    }
    final match = foremanForTimeClockPin(
      pin,
      widget.employees,
      preferredActorId: widget.preferredActorId,
    );
    if (match == null) {
      setState(() {
        _attempts++;
        _pin = '';
        _error = 'Incorrect foreman PIN.';
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.subtitle,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            KioskPinPad(
              pin: _pin,
              title: '',
              errorText: _error,
              onDigit: _onDigit,
              onBackspace: () {
                if (_pin.isEmpty) return;
                setState(() => _pin = _pin.substring(0, _pin.length - 1));
              },
              onClear: () => setState(() {
                _pin = '';
                _error = null;
              }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
