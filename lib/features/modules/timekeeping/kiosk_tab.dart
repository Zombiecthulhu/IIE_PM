import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/kiosk_mode_provider.dart';
import '../../../state/cross_project_providers.dart';
import '../../project/widgets/data_card.dart';
import 'field_sign_in_support.dart';
import 'kiosk/kiosk_foreman_pin_gate.dart';
import 'timekeeping_helpers.dart';

/// Entry point for kiosk mode from the Timekeeping tab.
class KioskTab extends ConsumerWidget {
  const KioskTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authNotifierProvider);
    final canEnter = canManageTimekeeping(auth.employeeRole);
    final ymd = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final signsAsync = ref.watch(signInsForDateProvider(ymd));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DataCard(
            title: 'Field kiosk',
            icon: Icons.tablet_mac_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Shared tablet mode: employees select their name, enter a '
                  '4-digit PIN, complete attestations, and sign in or out. '
                  'Foreman PIN is required to enter and exit kiosk mode.',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                if (canEnter)
                  FilledButton.icon(
                    onPressed: () async {
                      final emps =
                          await ref.read(allEmployeesProvider.future);
                      if (!context.mounted) return;
                      final ok = await showForemanPinGate(
                        context,
                        employees: emps,
                        title: 'Enter kiosk mode',
                        subtitle:
                            'Enter your foreman PIN to launch the field kiosk.',
                        preferredActorId: auth.employeeId,
                      );
                      if (ok && context.mounted) {
                        await ref.read(kioskModeProvider.notifier).enter(
                              workDateYmd: ymd,
                            );
                      }
                    },
                    icon: const Icon(Icons.fullscreen),
                    label: const Text('Enter kiosk mode'),
                  )
                else
                  const Text(
                    'Ask your foreman to launch kiosk mode on the shared device.',
                    style: TextStyle(fontSize: 13),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DataCard(
            title: "Today's sign-ins",
            icon: Icons.how_to_reg_outlined,
            child: signsAsync.when(
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => Text('$e'),
              data: (signs) {
                if (signs.isEmpty) {
                  return const Text('No sign-ins yet today.');
                }
                final open = activeSignInByEmployee(signs);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${signs.length} records · ${open.length} on site'),
                    const SizedBox(height: 8),
                    for (final s in signs.take(12))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '${s.employeeName} · '
                          '${s.isClockedIn ? 'On site' : 'Clocked out'}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
