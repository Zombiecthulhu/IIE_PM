import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';

/// Large 4-digit PIN entry pad for kiosk mode.
class KioskPinPad extends StatelessWidget {
  const KioskPinPad({
    super.key,
    required this.pin,
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
    this.title = 'Enter your PIN',
    this.subtitle,
    this.errorText,
  });

  final String pin;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final String title;
  final String? subtitle;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
          textAlign: TextAlign.center,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) {
            final filled = i < pin.length;
            return Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.accent : Colors.transparent,
                border: Border.all(
                  color: filled ? AppColors.accent : AppColors.border,
                  width: 2,
                ),
              ),
            );
          }),
        ),
        if (errorText != null && errorText!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            errorText!,
            style: TextStyle(color: Colors.red.shade800, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 28),
        _PadGrid(
          onDigit: onDigit,
          onBackspace: onBackspace,
          onClear: onClear,
        ),
      ],
    );
  }
}

class _PadGrid extends StatelessWidget {
  const _PadGrid({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '⌫'],
    ];
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 6.0;
        const cols = 3;
        final colW =
            ((c.maxWidth - gap * 2 * cols) / cols).clamp(64.0, 96.0);
        return Table(
          defaultColumnWidth: FixedColumnWidth(colW),
          children: [
            for (final row in keys)
              TableRow(
                children: [
                  for (final k in row)
                    Padding(
                      padding: const EdgeInsets.all(gap),
                      child: _PadKey(
                        label: k,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          if (k == '⌫') {
                            onBackspace();
                          } else if (k == 'C') {
                            onClear();
                          } else {
                            onDigit(k);
                          }
                        },
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 72,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: AppColors.navy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
