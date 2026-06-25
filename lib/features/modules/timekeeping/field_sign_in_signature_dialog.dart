import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:signature/signature.dart';

import '../../../core/theme/app_theme.dart';

/// Returns base64-encoded PNG or null if cancelled.
Future<String?> showFieldSignInSignatureDialog(
  BuildContext context, {
  String title = 'Sign to clock in',
  String prompt =
      'Draw your signature below to confirm attendance.',
}) async {
  final controller = SignatureController(
    penStrokeWidth: 2.5,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
    exportPenColor: Colors.black,
  );
  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      // Signature uses LayoutBuilder internally; it must get explicit width &
      // height or web hit-testing / dialog intrinsics throw (zero-size box).
      final mq = MediaQuery.sizeOf(ctx);
      final canvasW = (mq.width * 0.85).clamp(280.0, 420.0);
      const canvasH = 180.0;

      return AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: canvasW,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                prompt,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Signature(
                    controller: controller,
                    width: canvasW,
                    height: canvasH,
                    backgroundColor: Colors.grey.shade100,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: controller.clear,
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () async {
              if (controller.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Please sign before confirming'),
                  ),
                );
                return;
              }
              final bytes =
                  await controller.toPngBytes(width: 400, height: 200);
              if (!ctx.mounted) return;
              if (bytes == null || bytes.isEmpty) return;
              Navigator.pop(ctx, base64Encode(bytes));
            },
            child: const Text('Confirm'),
          ),
        ],
      );
    },
  );
  controller.dispose();
  return result;
}
