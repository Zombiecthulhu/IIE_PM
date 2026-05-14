import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/contact.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/data_card.dart';
import '../widgets/empty_state.dart';

class ContactsTab extends ConsumerWidget {
  const ContactsTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contactsByCompanyProvider(project.clientId));

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () =>
            ref.invalidate(contactsByCompanyProvider(project.clientId)),
      ),
      data: (contacts) {
        final pinnedId = project.contactId;
        final pinned = pinnedId == 0
            ? null
            : contacts.firstWhere(
                (c) => c.id == pinnedId,
                orElse: () => Contact(
                  id: 0,
                  name: project.contactDisplay,
                  firstName: '',
                  lastName: '',
                  companyId: project.clientId,
                  companyName: project.clientDisplay,
                  phone: '',
                  email: '',
                  active: true,
                ),
              );
        final others =
            contacts.where((c) => c.id != pinned?.id).toList();

        if (pinned == null && others.isEmpty) {
          return EmptyState(
            icon: Icons.contacts_outlined,
            title: 'No contacts found',
            subtitle: project.clientId == 0
                ? 'This project has no Client linked, so we cannot scope to a company.'
                : 'No contacts at ${project.clientDisplay} yet.',
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pinned != null) ...[
                DataCard(
                  title: 'Project Contact',
                  icon: Icons.push_pin_outlined,
                  trailing: TagChip(
                    text: project.clientDisplay,
                    color: AppColors.navy,
                  ),
                  child: _ContactRow(contact: pinned),
                ),
                const SizedBox(height: 12),
              ],
              DataCard(
                title:
                    'Contacts at ${project.clientDisplay.isEmpty ? 'this client' : project.clientDisplay}',
                icon: Icons.contacts_outlined,
                trailing: Text('${others.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    )),
                padding: EdgeInsets.zero,
                child: others.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No additional contacts.',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary),
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < others.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _ContactRow(contact: others[i]),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact});
  final Contact contact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.navy.withValues(alpha: 0.12),
            child: Text(
              _initials(contact),
              style: const TextStyle(
                color: AppColors.navy,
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
                Text(
                  contact.name.isEmpty
                      ? '${contact.firstName} ${contact.lastName}'.trim()
                      : contact.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
                if (contact.companyName.isNotEmpty)
                  Text(
                    contact.companyName,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
          if (contact.phone.isNotEmpty)
            _IconLink(
              icon: Icons.phone_outlined,
              label: contact.phone,
              uri: 'tel:${_digits(contact.phone)}',
            ),
          if (contact.email.isNotEmpty) ...[
            const SizedBox(width: 12),
            _IconLink(
              icon: Icons.mail_outline,
              label: contact.email,
              uri: 'mailto:${contact.email}',
            ),
          ],
        ],
      ),
    );
  }

  static String _initials(Contact c) {
    final fn = c.firstName.isNotEmpty
        ? c.firstName[0]
        : (c.name.isNotEmpty ? c.name[0] : '?');
    final ln = c.lastName.isNotEmpty
        ? c.lastName[0]
        : (c.name.contains(' ') ? c.name.split(' ').last[0] : '');
    return (fn + ln).toUpperCase();
  }

  static String _digits(String s) =>
      s.replaceAll(RegExp(r'[^0-9+]'), '');
}

class _IconLink extends StatelessWidget {
  const _IconLink({required this.icon, required this.label, required this.uri});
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
