import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/employee.dart';
import '../../state/cross_project_providers.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  bool _activeOnly = true;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allEmployeesProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allEmployeesProvider),
      ),
      data: (all) {
        Iterable<Employee> filtered = all;
        if (_activeOnly) {
          filtered = filtered.where((e) => e.active);
        }
        if (_query.isNotEmpty) {
          filtered = filtered.where((e) =>
              e.name.toLowerCase().contains(_query) ||
              e.firstName.toLowerCase().contains(_query) ||
              e.lastName.toLowerCase().contains(_query) ||
              e.role.toLowerCase().contains(_query) ||
              e.email.toLowerCase().contains(_query));
        }
        final list = filtered.toList()
          ..sort((a, b) {
            final aN =
                '${a.firstName} ${a.lastName}'.trim().toLowerCase();
            final bN =
                '${b.firstName} ${b.lastName}'.trim().toLowerCase();
            return aN.compareTo(bN);
          });

        // Group by role for clearer scanning.
        final byRole = <String, List<Employee>>{};
        for (final e in list) {
          byRole
              .putIfAbsent(e.role.isEmpty ? 'Unspecified' : e.role, () => [])
              .add(e);
        }
        final roles = byRole.keys.toList()..sort();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Toolbar(
                activeOnly: _activeOnly,
                onActiveOnly: (v) => setState(() => _activeOnly = v),
                query: _query,
                onQuery: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                shown: list.length,
                total: all.length,
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyState(
                  icon: Icons.group_outlined,
                  title: 'No users match your filter',
                )
              else
                for (final r in roles) ...[
                  DataCard(
                    title: r,
                    icon: Icons.work_outline,
                    trailing: Text('${byRole[r]!.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        )),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < byRole[r]!.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _UserRow(employee: byRole[r]![i]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.activeOnly,
    required this.onActiveOnly,
    required this.query,
    required this.onQuery,
    required this.shown,
    required this.total,
  });

  final bool activeOnly;
  final ValueChanged<bool> onActiveOnly;
  final String query;
  final ValueChanged<String> onQuery;
  final int shown;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.group_outlined,
                    size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                const Text('Users',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    )),
                const Spacer(),
                Text(
                  shown == total ? '$total users' : '$shown of $total',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search by name, role, or email…',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                    onChanged: onQuery,
                  ),
                ),
                const SizedBox(width: 12),
                FilterChip(
                  label: const Text('Active only',
                      style: TextStyle(fontSize: 11)),
                  selected: activeOnly,
                  onSelected: onActiveOnly,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.employee});
  final Employee employee;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: employee.active
                ? AppColors.navy.withValues(alpha: 0.12)
                : AppColors.statusInactive.withValues(alpha: 0.18),
            child: Text(
              _initials(employee),
              style: TextStyle(
                color: employee.active
                    ? AppColors.navy
                    : AppColors.statusInactive,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      employee.name.isEmpty
                          ? '${employee.firstName} ${employee.lastName}'
                              .trim()
                          : employee.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (!employee.active) ...[
                      const SizedBox(width: 6),
                      const TagChip(
                        text: 'Inactive',
                        color: AppColors.statusInactive,
                      ),
                    ],
                  ],
                ),
                if (employee.role.isNotEmpty)
                  Text(
                    employee.role,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (employee.phone.isNotEmpty)
            _IconLink(
              icon: Icons.phone_outlined,
              label: employee.phone,
              uri: 'tel:${_digits(employee.phone)}',
            ),
          if (employee.email.isNotEmpty) ...[
            const SizedBox(width: 8),
            _IconLink(
              icon: Icons.mail_outline,
              label: employee.email,
              uri: 'mailto:${employee.email}',
            ),
          ],
        ],
      ),
    );
  }

  static String _initials(Employee e) {
    final fn = e.firstName.isNotEmpty
        ? e.firstName[0]
        : (e.name.isNotEmpty ? e.name[0] : '?');
    final ln = e.lastName.isNotEmpty
        ? e.lastName[0]
        : (e.name.contains(' ') ? e.name.split(' ').last[0] : '');
    return (fn + ln).toUpperCase();
  }

  static String _digits(String s) =>
      s.replaceAll(RegExp(r'[^0-9+]'), '');
}

class _IconLink extends StatelessWidget {
  const _IconLink(
      {required this.icon, required this.label, required this.uri});
  final IconData icon;
  final String label;
  final String uri;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: () async {
          final u = Uri.tryParse(uri);
          if (u != null) await launchUrl(u);
        },
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppColors.navy),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
