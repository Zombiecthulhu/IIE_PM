import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../state/active_tab_provider.dart';

/// Generic "Coming soon" tab content. Each non-Summary tab renders this with
/// its own [ProjectTab] for icon + label.
class PlaceholderTab extends StatelessWidget {
  const PlaceholderTab({super.key, required this.tab, required this.project});

  final ProjectTab tab;
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(tab.icon, size: 18, color: AppColors.navy),
                  const SizedBox(width: 8),
                  Text(
                    tab.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.4)),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Text(
                      'COMING SOON',
                      style: TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Project: ${project.projectNumber} · ${project.name}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Client: ${project.clientDisplay}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              const Text(
                'This tab is part of the Layout & Flow scaffold. Functionality '
                'will be wired to Baserow in a follow-up step.',
                style: TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
