import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../models/employee.dart';
import '../../../../models/field_sign_in.dart';
import '../field_sign_in_support.dart';

/// Searchable, role-sectioned employee picker for kiosk (step 1: select name).
class KioskEmployeePicker extends StatefulWidget {
  const KioskEmployeePicker({
    super.key,
    required this.employees,
    required this.signInsToday,
    required this.onSelect,
  });

  final List<Employee> employees;
  final List<FieldSignIn> signInsToday;
  final ValueChanged<Employee> onSelect;

  @override
  State<KioskEmployeePicker> createState() => _KioskEmployeePickerState();
}

class _KioskEmployeePickerState extends State<KioskEmployeePicker> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final q = _filter.trim().toLowerCase();
    final active = widget.employees.where((e) {
      if (!e.active) return false;
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q);
    }).toList()
      ..sort(compareEmployeesByLastName);

    final onSite = activeSignInByEmployee(widget.signInsToday);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Select your name',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Tap your name, then enter your PIN to clock in or out.',
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        TextField(
          decoration: InputDecoration(
            labelText: 'Search name',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onChanged: (v) => setState(() => _filter = v),
        ),
        const SizedBox(height: 16),
        ...active.map((emp) {
          final open = onSite[emp.id];
          final clockedIn = open != null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: clockedIn
                  ? AppColors.statusActive.withValues(alpha: 0.12)
                  : Colors.white,
              borderRadius: BorderRadius.circular(12),
              elevation: 1,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => widget.onSelect(emp),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: clockedIn
                            ? AppColors.statusActive
                            : AppColors.navy.withValues(alpha: 0.12),
                        foregroundColor:
                            clockedIn ? Colors.white : AppColors.navy,
                        child: Icon(
                          clockedIn ? Icons.how_to_reg : Icons.person_outline,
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
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              clockedIn ? 'On site — tap to clock out' : 'Tap to clock in',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: AppColors.navy.withValues(alpha: 0.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        if (active.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No employees match your search.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
