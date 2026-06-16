import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/layout_breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../data/companies_repository.dart';
import '../../data/contacts_repository.dart';
import '../../models/company.dart';
import '../../models/contact.dart';
import '../../state/cross_project_providers.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

enum _DirectoryTab { clients, contacts }

class DirectoryPage extends ConsumerStatefulWidget {
  const DirectoryPage({super.key});

  @override
  ConsumerState<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends ConsumerState<DirectoryPage> {
  _DirectoryTab _tab = _DirectoryTab.clients;
  String _query = '';
  bool _activeOnly = true;

  @override
  Widget build(BuildContext context) {
    final companiesAsync = ref.watch(allCompaniesProvider);
    final contactsAsync = ref.watch(allContactsProvider);

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final phone = AppBreakpoints.isPhone(c.maxWidth);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppBreakpoints.pageHorizontalPadding(c.maxWidth),
                16,
                AppBreakpoints.pageHorizontalPadding(c.maxWidth),
                8,
              ),
              child: phone
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _DirectoryTitle(),
                        const SizedBox(height: 8),
                        _DirectoryControls(
                          tab: _tab,
                          onTab: (t) => setState(() => _tab = t),
                          query: _query,
                          onQuery: (v) =>
                              setState(() => _query = v.trim().toLowerCase()),
                          activeOnly: _activeOnly,
                          onActiveOnly: (v) => setState(() => _activeOnly = v),
                          onAdd: () => _onAdd(context),
                          phone: true,
                        ),
                      ],
                    )
                  : Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const _DirectoryTitle(),
                        _DirectoryControls(
                          tab: _tab,
                          onTab: (t) => setState(() => _tab = t),
                          query: _query,
                          onQuery: (v) =>
                              setState(() => _query = v.trim().toLowerCase()),
                          activeOnly: _activeOnly,
                          onActiveOnly: (v) => setState(() => _activeOnly = v),
                          onAdd: () => _onAdd(context),
                          phone: false,
                        ),
                      ],
                    ),
            );
          },
        ),
        Expanded(
          child: _tab == _DirectoryTab.clients
              ? _ClientsList(
                  async: companiesAsync,
                  query: _query,
                  activeOnly: _activeOnly,
                )
              : _ContactsList(
                  async: contactsAsync,
                  query: _query,
                  activeOnly: _activeOnly,
                ),
        ),
      ],
    );
  }

  Future<void> _onAdd(BuildContext context) async {
    if (_tab == _DirectoryTab.clients) {
      final ok = await _NewClientDialog.show(context);
      if (ok == true) ref.invalidate(allCompaniesProvider);
    } else {
      final ok = await _NewContactDialog.show(context);
      if (ok == true) {
        ref.invalidate(allContactsProvider);
        ref.invalidate(allCompaniesProvider);
      }
    }
  }
}

class _DirectoryTitle extends StatelessWidget {
  const _DirectoryTitle();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.perm_contact_calendar_outlined,
          size: 16,
          color: AppColors.navy,
        ),
        SizedBox(width: 8),
        Text(
          'Directory',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _DirectoryControls extends StatelessWidget {
  const _DirectoryControls({
    required this.tab,
    required this.onTab,
    required this.query,
    required this.onQuery,
    required this.activeOnly,
    required this.onActiveOnly,
    required this.onAdd,
    required this.phone,
  });

  final _DirectoryTab tab;
  final ValueChanged<_DirectoryTab> onTab;
  final String query;
  final ValueChanged<String> onQuery;
  final bool activeOnly;
  final ValueChanged<bool> onActiveOnly;
  final VoidCallback onAdd;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final search = TextField(
      decoration: const InputDecoration(
        hintText: 'Search directory...',
        prefixIcon: Icon(Icons.search, size: 18),
        isDense: true,
      ),
      onChanged: onQuery,
    );
    final segments = SegmentedButton<_DirectoryTab>(
      segments: const [
        ButtonSegment(
          value: _DirectoryTab.clients,
          icon: Icon(Icons.business_outlined, size: 14),
          label: Text('Clients', style: TextStyle(fontSize: 11.5)),
        ),
        ButtonSegment(
          value: _DirectoryTab.contacts,
          icon: Icon(Icons.contacts_outlined, size: 14),
          label: Text('Contacts', style: TextStyle(fontSize: 11.5)),
        ),
      ],
      selected: {tab},
      onSelectionChanged: (s) => onTab(s.first),
    );
    final chip = FilterChip(
      label: const Text('Active only', style: TextStyle(fontSize: 11)),
      selected: activeOnly,
      onSelected: onActiveOnly,
      visualDensity: VisualDensity.compact,
    );
    final addBtn = FilledButton.icon(
      onPressed: onAdd,
      icon: const Icon(Icons.add, size: 16),
      label: Text(tab == _DirectoryTab.clients ? 'New Client' : 'New Contact'),
    );

    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          segments,
          const SizedBox(height: 8),
          search,
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [chip, addBtn]),
        ],
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        segments,
        SizedBox(width: 280, child: search),
        chip,
        addBtn,
      ],
    );
  }
}

class _ClientsList extends StatelessWidget {
  const _ClientsList({
    required this.async,
    required this.query,
    required this.activeOnly,
  });
  final AsyncValue<List<Company>> async;
  final String query;
  final bool activeOnly;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(error: e),
      data: (all) {
        Iterable<Company> filtered = all;
        if (activeOnly) filtered = filtered.where((c) => c.active);
        if (query.isNotEmpty) {
          filtered = filtered.where(
            (c) =>
                c.name.toLowerCase().contains(query) ||
                c.phone.toLowerCase().contains(query) ||
                c.billingAddress.toLowerCase().contains(query),
          );
        }
        final list = filtered.toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.business_outlined,
            title: 'No clients match your filter',
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: DataCard(
            title: 'Clients',
            icon: Icons.business_outlined,
            trailing: Text(
              '${list.length}',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _ClientRow(company: list[i]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ContactsList extends StatelessWidget {
  const _ContactsList({
    required this.async,
    required this.query,
    required this.activeOnly,
  });
  final AsyncValue<List<Contact>> async;
  final String query;
  final bool activeOnly;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(error: e),
      data: (all) {
        Iterable<Contact> filtered = all;
        if (activeOnly) filtered = filtered.where((c) => c.active);
        if (query.isNotEmpty) {
          filtered = filtered.where(
            (c) =>
                c.name.toLowerCase().contains(query) ||
                c.firstName.toLowerCase().contains(query) ||
                c.lastName.toLowerCase().contains(query) ||
                c.companyName.toLowerCase().contains(query) ||
                c.phone.toLowerCase().contains(query) ||
                c.email.toLowerCase().contains(query),
          );
        }
        final list = filtered.toList();
        final byCompany = <String, List<Contact>>{};
        for (final c in list) {
          final company = c.companyName.trim().isEmpty
              ? 'Unassigned Company'
              : c.companyName.trim();
          byCompany.putIfAbsent(company, () => []).add(c);
        }
        final companies = byCompany.keys.toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        for (final company in companies) {
          byCompany[company]!.sort(
            (a, b) => _contactDisplayName(
              a,
            ).toLowerCase().compareTo(_contactDisplayName(b).toLowerCase()),
          );
        }
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.contacts_outlined,
            title: 'No contacts match your filter',
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            children: [
              for (final company in companies) ...[
                DataCard(
                  title: company,
                  icon: Icons.business_outlined,
                  trailing: Text(
                    '${byCompany[company]!.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < byCompany[company]!.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _ContactRow(contact: byCompany[company]![i]),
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

class _ClientRow extends StatelessWidget {
  const _ClientRow({required this.company});
  final Company company;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _ClientDetailsDialog.show(context, company),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        company.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      if (!company.active) ...[
                        const SizedBox(width: 6),
                        const TagChip(
                          text: 'Inactive',
                          color: AppColors.statusInactive,
                        ),
                      ],
                    ],
                  ),
                  if (company.billingAddress.isNotEmpty)
                    Text(
                      company.billingAddress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (company.phone.isNotEmpty)
              _IconLink(
                icon: Icons.phone_outlined,
                label: company.phone,
                uri: 'tel:${company.phone.replaceAll(RegExp(r'[^0-9+]'), '')}',
              ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.navy),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact});
  final Contact contact;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _ContactDetailsDialog.show(context, contact),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _contactDisplayName(contact),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      if (!contact.active) ...[
                        const SizedBox(width: 6),
                        const TagChip(
                          text: 'Inactive',
                          color: AppColors.statusInactive,
                        ),
                      ],
                    ],
                  ),
                  if (contact.companyName.isNotEmpty)
                    Text(
                      contact.companyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (contact.phone.isNotEmpty)
              _IconLink(
                icon: Icons.phone_outlined,
                label: contact.phone,
                uri: 'tel:${contact.phone.replaceAll(RegExp(r'[^0-9+]'), '')}',
              ),
            if (contact.email.isNotEmpty) ...[
              const SizedBox(width: 8),
              _IconLink(
                icon: Icons.mail_outline,
                label: contact.email,
                uri: 'mailto:${contact.email}',
              ),
            ],
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.navy),
          ],
        ),
      ),
    );
  }
}

class _ClientDetailsDialog extends StatelessWidget {
  const _ClientDetailsDialog({required this.company});
  final Company company;

  static Future<void> show(BuildContext context, Company company) {
    return showDialog<void>(
      context: context,
      builder: (_) => _ClientDetailsDialog(company: company),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxW = AppBreakpoints.dialogMaxWidth(context);
    return AlertDialog(
      title: Text(company.name),
      content: SizedBox(
        width: maxW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow(
              label: 'Status',
              value: company.active ? 'Active' : 'Inactive',
            ),
            _DetailRow(
              label: 'Phone',
              value: company.phone.isEmpty ? '—' : company.phone,
            ),
            _DetailRow(
              label: 'Billing Address',
              value: company.billingAddress.isEmpty
                  ? '—'
                  : company.billingAddress,
            ),
            _DetailRow(
              label: 'Payment Terms',
              value: company.paymentTerms.isEmpty
                  ? '—'
                  : company.paymentTerms.join(', '),
            ),
            _DetailRow(
              label: 'Primary Contact ID',
              value: company.primaryContactId == 0
                  ? '—'
                  : '${company.primaryContactId}',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _ContactDetailsDialog extends StatelessWidget {
  const _ContactDetailsDialog({required this.contact});
  final Contact contact;

  static Future<void> show(BuildContext context, Contact contact) {
    return showDialog<void>(
      context: context,
      builder: (_) => _ContactDetailsDialog(contact: contact),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxW = AppBreakpoints.dialogMaxWidth(context);
    return AlertDialog(
      title: Text(_contactDisplayName(contact)),
      content: SizedBox(
        width: maxW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow(
              label: 'Status',
              value: contact.active ? 'Active' : 'Inactive',
            ),
            _DetailRow(
              label: 'Company',
              value: contact.companyName.isEmpty ? '—' : contact.companyName,
            ),
            _DetailRow(
              label: 'First Name',
              value: contact.firstName.isEmpty ? '—' : contact.firstName,
            ),
            _DetailRow(
              label: 'Last Name',
              value: contact.lastName.isEmpty ? '—' : contact.lastName,
            ),
            _DetailRow(
              label: 'Phone',
              value: contact.phone.isEmpty ? '—' : contact.phone,
            ),
            _DetailRow(
              label: 'Email',
              value: contact.email.isEmpty ? '—' : contact.email,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _contactDisplayName(Contact contact) {
  return contact.name.isEmpty
      ? '${contact.firstName} ${contact.lastName}'.trim()
      : contact.name;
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
          child: Icon(icon, size: 14, color: AppColors.navy),
        ),
      ),
    );
  }
}

class _NewClientDialog extends ConsumerStatefulWidget {
  const _NewClientDialog();
  static Future<bool?> show(BuildContext context) => showDialog<bool>(
    context: context,
    builder: (_) => const _NewClientDialog(),
  );
  @override
  ConsumerState<_NewClientDialog> createState() => _NewClientDialogState();
}

class _NewClientDialogState extends ConsumerState<_NewClientDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _billing = TextEditingController();
  bool _active = true;
  bool _saving = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _billing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Client'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Company Name *',
                  isDense: true,
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _billing,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Billing Address',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                dense: true,
                value: _active,
                onChanged: _saving ? null : (v) => setState(() => _active = v),
                title: const Text('Active', style: TextStyle(fontSize: 12)),
                contentPadding: EdgeInsets.zero,
              ),
              if (_error != null)
                Text(
                  'Create failed: $_error',
                  style: const TextStyle(
                    color: AppColors.statusInactive,
                    fontSize: 11.5,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  setState(() {
                    _saving = true;
                    _error = null;
                  });
                  try {
                    await ref
                        .read(companiesRepositoryProvider)
                        .create(
                          CompanyInput(
                            name: _name.text.trim(),
                            phone: _phone.text.trim(),
                            billingAddress: _billing.text.trim(),
                            active: _active,
                          ),
                        );
                    if (!context.mounted) return;
                    Navigator.of(context).pop(true);
                  } catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _saving = false;
                      _error = e;
                    });
                  }
                },
          child: Text(_saving ? 'Saving...' : 'Create'),
        ),
      ],
    );
  }
}

class _NewContactDialog extends ConsumerStatefulWidget {
  const _NewContactDialog();
  static Future<bool?> show(BuildContext context) => showDialog<bool>(
    context: context,
    builder: (_) => const _NewContactDialog(),
  );
  @override
  ConsumerState<_NewContactDialog> createState() => _NewContactDialogState();
}

class _NewContactDialogState extends ConsumerState<_NewContactDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _active = true;
  int? _companyId;
  bool _saving = false;
  Object? _error;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final companiesAsync = ref.watch(allCompaniesProvider);
    return AlertDialog(
      title: const Text('New Contact'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _firstName,
                decoration: const InputDecoration(
                  labelText: 'First Name *',
                  isDense: true,
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _lastName,
                decoration: const InputDecoration(
                  labelText: 'Last Name *',
                  isDense: true,
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              companiesAsync.when(
                loading: () => const LinearProgressIndicator(minHeight: 2),
                error: (e, _) => Text(
                  'Failed to load clients: $e',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.statusInactive,
                  ),
                ),
                data: (companies) => DropdownButtonFormField<int>(
                  initialValue: _companyId,
                  decoration: const InputDecoration(
                    labelText: 'Company *',
                    isDense: true,
                  ),
                  items: [
                    for (final c
                        in companies..sort(
                          (a, b) => a.name.toLowerCase().compareTo(
                            b.name.toLowerCase(),
                          ),
                        ))
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  validator: (v) => v == null ? 'Required' : null,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _companyId = v),
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _email,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                dense: true,
                value: _active,
                onChanged: _saving ? null : (v) => setState(() => _active = v),
                title: const Text('Active', style: TextStyle(fontSize: 12)),
                contentPadding: EdgeInsets.zero,
              ),
              if (_error != null)
                Text(
                  'Create failed: $_error',
                  style: const TextStyle(
                    color: AppColors.statusInactive,
                    fontSize: 11.5,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  setState(() {
                    _saving = true;
                    _error = null;
                  });
                  try {
                    await ref
                        .read(contactsRepositoryProvider)
                        .create(
                          ContactInput(
                            firstName: _firstName.text.trim(),
                            lastName: _lastName.text.trim(),
                            companyId: _companyId!,
                            phone: _phone.text.trim(),
                            email: _email.text.trim(),
                            active: _active,
                          ),
                        );
                    if (!context.mounted) return;
                    Navigator.of(context).pop(true);
                  } catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _saving = false;
                      _error = e;
                    });
                  }
                },
          child: Text(_saving ? 'Saving...' : 'Create'),
        ),
      ],
    );
  }
}
