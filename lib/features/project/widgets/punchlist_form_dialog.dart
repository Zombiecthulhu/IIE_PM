import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/punchlist_repository.dart';
import '../../../models/employee.dart';
import '../../../models/punchlist_item.dart';

class PunchlistFormDialog extends StatefulWidget {
  const PunchlistFormDialog({
    super.key,
    required this.projectId,
    required this.employees,
    this.initial,
    this.defaultCreatedById,
  });

  final int projectId;
  final List<Employee> employees;
  final PunchlistItem? initial;
  final int? defaultCreatedById;

  static Future<PunchlistInput?> show(
    BuildContext context, {
    required int projectId,
    required List<Employee> employees,
    PunchlistItem? initial,
    int? defaultCreatedById,
  }) {
    return showDialog<PunchlistInput>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PunchlistFormDialog(
        projectId: projectId,
        employees: employees,
        initial: initial,
        defaultCreatedById: defaultCreatedById,
      ),
    );
  }

  @override
  State<PunchlistFormDialog> createState() => _PunchlistFormDialogState();
}

class _PunchlistFormDialogState extends State<PunchlistFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _dueDate = TextEditingController();
  final _completedDate = TextEditingController();
  String _status = 'Open';
  String _priority = 'Medium';
  int? _assignedToId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _title.text = initial.title;
      _location.text = initial.location;
      _description.text = initial.description;
      _dueDate.text = initial.dueDate;
      _completedDate.text = initial.completedDate;
      _status = initial.status.isEmpty ? 'Open' : initial.status;
      _priority = initial.priority.isEmpty ? 'Medium' : initial.priority;
      final assignee = widget.employees
          .where((e) => _displayName(e) == initial.assignedTo)
          .toList();
      _assignedToId = assignee.isEmpty ? null : assignee.first.id;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    _dueDate.dispose();
    _completedDate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null ? 'New Punchlist Item' : 'Edit Punchlist Item',
      ),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Title *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: 'Open', child: Text('Open')),
                          DropdownMenuItem(
                            value: 'In Progress',
                            child: Text('In Progress'),
                          ),
                          DropdownMenuItem(
                            value: 'Complete',
                            child: Text('Complete'),
                          ),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? 'Open'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _priority,
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'High', child: Text('High')),
                          DropdownMenuItem(
                            value: 'Medium',
                            child: Text('Medium'),
                          ),
                          DropdownMenuItem(value: 'Low', child: Text('Low')),
                        ],
                        onChanged: (v) =>
                            setState(() => _priority = v ?? 'Medium'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _assignedToId,
                  decoration: const InputDecoration(labelText: 'Assigned To'),
                  items: [
                    const DropdownMenuItem<int>(
                      value: null,
                      child: Text('— Unassigned —'),
                    ),
                    ...widget.employees
                        .where((e) => e.active)
                        .map(
                          (e) => DropdownMenuItem<int>(
                            value: e.id,
                            child: Text(_displayName(e)),
                          ),
                        ),
                  ],
                  onChanged: (v) => setState(() => _assignedToId = v),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(labelText: 'Location'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 8),
                _DateField(label: 'Due Date', controller: _dueDate),
                const SizedBox(height: 8),
                _DateField(label: 'Completed Date', controller: _completedDate),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(
              PunchlistInput(
                title: _title.text.trim(),
                projectId: widget.projectId,
                status: _status,
                priority: _priority,
                assignedToId: _assignedToId,
                location: _location.text.trim(),
                description: _description.text.trim(),
                dueDate: _dueDate.text.trim(),
                completedDate: _completedDate.text.trim(),
                createdById: widget.defaultCreatedById,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }

  String _displayName(Employee e) =>
      e.firstName.isNotEmpty ? '${e.firstName} ${e.lastName}'.trim() : e.name;
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.controller});
  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          onPressed: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(controller.text) ?? now,
              firstDate: DateTime(2020),
              lastDate: DateTime(now.year + 10),
            );
            if (picked == null) return;
            controller.text =
                '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
          },
          icon: const Icon(
            Icons.calendar_today,
            size: 16,
            color: AppColors.navy,
          ),
        ),
      ),
    );
  }
}
