import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../data/change_order_audit_repository.dart';
import '../../data/change_order_line_items_repository.dart';
import '../../data/change_orders_repository.dart';
import '../../models/change_order.dart';
import '../../models/change_order_audit_log.dart';
import '../../state/auth_session_notifier.dart';
import '../../state/change_order_permissions.dart';
import '../../state/change_orders_providers.dart';
import '../project/widgets/data_card.dart';
import 'change_order_header_form.dart';
import 'change_order_line_editor.dart';
import 'change_order_ui.dart';

/// Create or view/edit a single change order: header, line-item grid with live
/// total, gated status workflow actions, and audit history.
class ChangeOrderDetailPage extends ConsumerStatefulWidget {
  const ChangeOrderDetailPage({
    super.key,
    required this.projectId,
    this.projectLabel = '',
    this.existing,
  });

  final int projectId;
  final String projectLabel;
  final ChangeOrder? existing;

  @override
  ConsumerState<ChangeOrderDetailPage> createState() =>
      _ChangeOrderDetailPageState();
}

class _ChangeOrderDetailPageState extends ConsumerState<ChangeOrderDetailPage> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _scheduleDays = TextEditingController(text: '0');
  final _customerPo = TextEditingController();
  final _notes = TextEditingController();

  String? _pricingMethod;
  String? _reason;
  late ChangeOrderStatus _status;
  final List<LineDraft> _drafts = [];

  ChangeOrder? _co;
  List<ChangeOrderAuditEntry> _audit = const [];
  bool _loading = true;
  bool _saving = false;
  Object? _err;

  bool get _isNew => _co == null;

  @override
  void initState() {
    super.initState();
    _co = widget.existing;
    final co = widget.existing;
    if (co != null) {
      _title.text = co.title;
      _description.text = co.description;
      _scheduleDays.text = co.scheduleImpactDays.toInt().toString();
      _customerPo.text = co.customerPo;
      _notes.text = co.notes;
      _pricingMethod = co.pricingMethod.isEmpty ? null : co.pricingMethod;
      _reason = co.reason.isEmpty ? null : co.reason;
      _status = co.status;
      _loadLinesAndAudit(co.id);
    } else {
      _status = ChangeOrderStatus.draft;
      _drafts.add(LineDraft());
      _loading = false;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _scheduleDays.dispose();
    _customerPo.dispose();
    _notes.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _loadLinesAndAudit(int coId) async {
    setState(() => _loading = true);
    try {
      final lines = await ref
          .read(changeOrderLineItemsRepositoryProvider)
          .fetchByChangeOrder(coId);
      final audit = await ref
          .read(changeOrderAuditRepositoryProvider)
          .fetchForChangeOrder(coId);
      if (!mounted) return;
      setState(() {
        for (final d in _drafts) {
          d.dispose();
        }
        _drafts
          ..clear()
          ..addAll(lines.map(LineDraft.fromItem));
        if (_drafts.isEmpty) _drafts.add(LineDraft());
        _audit = audit;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = e;
          _loading = false;
        });
      }
    }
  }

  num get _costImpact =>
      _drafts.fold<num>(0, (sum, d) => sum + d.lineTotal);

  String get _todayYmd => DateFormat('yyyy-MM-dd').format(DateTime.now());

  void _refreshProviders() {
    ref.invalidate(allChangeOrdersProvider);
    ref.invalidate(changeOrdersForProjectProvider(widget.projectId));
    final id = _co?.id;
    if (id != null) {
      ref.invalidate(changeOrderLineItemsProvider(id));
      ref.invalidate(changeOrderAuditProvider(id));
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _err = null;
    });
    final repo = ref.read(changeOrdersRepositoryProvider);
    final actorId = ref.read(authNotifierProvider).employeeId;
    final scheduleDays = num.tryParse(_scheduleDays.text.trim()) ?? 0;
    try {
      ChangeOrder saved;
      if (_isNew) {
        final number = await repo.nextNumberForProject(widget.projectId);
        saved = await repo.create(ChangeOrderInput(
          number: number,
          title: _title.text.trim(),
          projectId: widget.projectId,
          status: _status,
          pricingMethod: _pricingMethod,
          reason: _reason,
          description: _description.text.trim(),
          costImpact: _costImpact,
          scheduleImpactDays: scheduleDays,
          dateInitiated: _todayYmd,
          requestedById: actorId,
        ));
      } else {
        saved = await repo.update(_co!.id, {
          'Title': _title.text.trim(),
          if (_pricingMethod != null) 'Pricing Method': _pricingMethod,
          if (_reason != null) 'Reason': _reason,
          'Description': _description.text.trim(),
          'Cost Impact': _costImpact,
          'Schedule Impact Days': scheduleDays,
          'Customer PO #': _customerPo.text.trim(),
          'Notes': _notes.text.trim(),
        });
      }
      await ref
          .read(changeOrderLineItemsRepositoryProvider)
          .replaceForChangeOrder(
            changeOrderId: saved.id,
            desired: _drafts.map((d) => d.toInput()).toList(),
          );
      await ref.read(changeOrderAuditRepositoryProvider).append(
            ChangeOrderAuditInput(
              timestampIso: DateTime.now().toUtc().toIso8601String(),
              action: _isNew
                  ? ChangeOrderAuditAction.create
                  : ChangeOrderAuditAction.update,
              entityRowId: saved.id,
              summary: _isNew
                  ? 'Created ${saved.number} (${coMoney(_costImpact)})'
                  : 'Updated ${saved.number} (${coMoney(_costImpact)})',
              actorId: actorId,
              afterJson: jsonEncode(saved.auditSnapshot()),
            ),
          );
      _co = saved;
      _refreshProviders();
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${saved.number}')),
      );
      await _loadLinesAndAudit(saved.id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = e;
          _saving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _changeStatus(ChangeOrderStatus next) async {
    final co = _co;
    if (co == null) return;
    setState(() => _saving = true);
    final repo = ref.read(changeOrdersRepositoryProvider);
    final actorId = ref.read(authNotifierProvider).employeeId;
    final before = co.auditSnapshot();
    final body = <String, dynamic>{'Status': changeOrderStatusLabel(next)};
    switch (next) {
      case ChangeOrderStatus.submitted:
        if (co.dateSubmitted.isEmpty) body['Date Submitted'] = _todayYmd;
      case ChangeOrderStatus.approved:
        body['Date Approved'] = _todayYmd;
        if (actorId != null) body['Approved By'] = [actorId];
      case ChangeOrderStatus.rejected:
      case ChangeOrderStatus.voided:
      case ChangeOrderStatus.draft:
        break;
    }
    try {
      final saved = await repo.update(co.id, body);
      await ref.read(changeOrderAuditRepositoryProvider).append(
            ChangeOrderAuditInput(
              timestampIso: DateTime.now().toUtc().toIso8601String(),
              action: ChangeOrderAuditAction.statusChange,
              entityRowId: co.id,
              summary:
                  '${co.number}: ${changeOrderStatusLabel(co.status)} → '
                  '${changeOrderStatusLabel(next)}',
              actorId: actorId,
              beforeJson: jsonEncode(before),
              afterJson: jsonEncode(saved.auditSnapshot()),
            ),
          );
      _co = saved;
      _refreshProviders();
      if (!mounted) return;
      setState(() {
        _status = next;
        _saving = false;
      });
      await _loadLinesAndAudit(co.id);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = ref.watch(canManageChangeOrdersProvider);
    final co = _co;
    final title = co == null ? 'New change order' : co.number;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (co != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: ChangeOrderStatusChip(status: _status)),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.projectLabel.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        widget.projectLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  DataCard(
                    title: 'Details',
                    icon: Icons.published_with_changes_outlined,
                    child: ChangeOrderHeaderForm(
                      enabled: canManage && !_saving,
                      title: _title,
                      description: _description,
                      scheduleDays: _scheduleDays,
                      customerPo: _customerPo,
                      notes: _notes,
                      pricingMethod: _pricingMethod,
                      reason: _reason,
                      onPricingChanged: (v) =>
                          setState(() => _pricingMethod = v),
                      onReasonChanged: (v) => setState(() => _reason = v),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DataCard(
                    title: 'Cost breakdown',
                    icon: Icons.request_quote_outlined,
                    child: ChangeOrderLineEditor(
                      drafts: _drafts,
                      enabled: canManage && !_saving,
                      onChanged: () => setState(() {}),
                      onAdd: () => setState(() => _drafts.add(LineDraft())),
                      onRemove: (i) => setState(() {
                        _drafts.removeAt(i).dispose();
                        if (_drafts.isEmpty) _drafts.add(LineDraft());
                      }),
                    ),
                  ),
                  if (_err != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Text(
                        '$_err',
                        style: TextStyle(
                          color: Colors.red.shade800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  if (canManage) ...[
                    const SizedBox(height: 12),
                    _actions(co),
                  ],
                  if (co != null) ...[
                    const SizedBox(height: 12),
                    _auditCard(),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _actions(ChangeOrder? co) {
    final transitions =
        co == null ? const <ChangeOrderStatus>[] : changeOrderNextStatuses(_status);
    return DataCard(
      title: 'Actions',
      icon: Icons.bolt_outlined,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(_isNew ? 'Create change order' : 'Save changes'),
          ),
          for (final s in transitions)
            OutlinedButton(
              onPressed: _saving ? null : () => _changeStatus(s),
              child: Text(_statusActionLabel(s)),
            ),
        ],
      ),
    );
  }

  String _statusActionLabel(ChangeOrderStatus s) {
    switch (s) {
      case ChangeOrderStatus.submitted:
        return _status == ChangeOrderStatus.rejected ? 'Resubmit' : 'Submit';
      case ChangeOrderStatus.approved:
        return 'Approve';
      case ChangeOrderStatus.rejected:
        return 'Reject';
      case ChangeOrderStatus.voided:
        return 'Void';
      case ChangeOrderStatus.draft:
        return 'Mark draft';
    }
  }

  Widget _auditCard() {
    return DataCard(
      title: 'History',
      icon: Icons.history,
      child: _audit.isEmpty
          ? const Text(
              'No history yet.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            )
          : Column(
              children: [
                for (final e in _audit)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.circle, size: 7,
                            color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.summary,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _auditMeta(e),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  String _auditMeta(ChangeOrderAuditEntry e) {
    final who = e.actorName.isEmpty ? 'Unknown' : e.actorName;
    final when = _fmtTimestamp(e.timestamp);
    return '$who · $when';
  }

  String _fmtTimestamp(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('MMM d, y h:mm a').format(dt.toLocal());
  }
}
