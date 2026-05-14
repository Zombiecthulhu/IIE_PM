import 'package:flutter/material.dart';

import '../../../data/calendar_repository.dart';
import '../../../models/calendar_event.dart';
import '../../../models/project.dart';

class CalendarEventFormDialog extends StatefulWidget {
  const CalendarEventFormDialog({
    super.key,
    required this.projects,
    this.initial,
    this.fixedProjectId,
    this.defaultCreatedById,
    this.presetDate,
  });

  final List<Project> projects;
  final CalendarEvent? initial;
  final int? fixedProjectId;
  final int? defaultCreatedById;
  final String? presetDate;

  static Future<CalendarEventInput?> show(
    BuildContext context, {
    required List<Project> projects,
    CalendarEvent? initial,
    int? fixedProjectId,
    int? defaultCreatedById,
    String? presetDate,
  }) {
    return showDialog<CalendarEventInput>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CalendarEventFormDialog(
        projects: projects,
        initial: initial,
        fixedProjectId: fixedProjectId,
        defaultCreatedById: defaultCreatedById,
        presetDate: presetDate,
      ),
    );
  }

  @override
  State<CalendarEventFormDialog> createState() =>
      _CalendarEventFormDialogState();
}

class _CalendarEventFormDialogState extends State<CalendarEventFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _date = TextEditingController();
  final _endDate = TextEditingController();
  final _time = TextEditingController();
  final _description = TextEditingController();
  String _eventType = 'Meeting';
  int? _projectId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _projectId = widget.fixedProjectId ?? initial?.projectId;
    if (initial != null) {
      _title.text = initial.title;
      _date.text = initial.date;
      _endDate.text = initial.endDate;
      _time.text = initial.time;
      _description.text = initial.description;
      _eventType = initial.eventType.isEmpty ? 'Meeting' : initial.eventType;
    } else if (widget.presetDate != null && widget.presetDate!.isNotEmpty) {
      _date.text = widget.presetDate!;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _date.dispose();
    _endDate.dispose();
    _time.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null ? 'New Calendar Event' : 'Edit Calendar Event',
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
                if (widget.fixedProjectId == null)
                  DropdownButtonFormField<int>(
                    initialValue: _projectId,
                    decoration: const InputDecoration(labelText: 'Project *'),
                    items: [
                      for (final p in widget.projects)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            '${p.projectNumber.isEmpty ? '—' : p.projectNumber}  ·  ${p.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    validator: (v) => v == null ? 'Required' : null,
                    onChanged: (v) => setState(() => _projectId = v),
                  ),
                if (widget.fixedProjectId == null) const SizedBox(height: 8),
                _DateField(
                  label: 'Date *',
                  controller: _date,
                  requiredField: true,
                ),
                const SizedBox(height: 8),
                _DateField(label: 'End Date', controller: _endDate),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _time,
                  decoration: const InputDecoration(labelText: 'Time'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _eventType,
                  decoration: const InputDecoration(labelText: 'Event Type'),
                  items: const [
                    DropdownMenuItem(value: 'Meeting', child: Text('Meeting')),
                    DropdownMenuItem(
                      value: 'Reminder',
                      child: Text('Reminder'),
                    ),
                    DropdownMenuItem(
                      value: 'Deadline',
                      child: Text('Deadline'),
                    ),
                    DropdownMenuItem(
                      value: 'Inspection',
                      child: Text('Inspection'),
                    ),
                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                  ],
                  onChanged: (v) => setState(() => _eventType = v ?? 'Meeting'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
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
            final projectId = widget.fixedProjectId ?? _projectId;
            if (projectId == null) return;
            Navigator.of(context).pop(
              CalendarEventInput(
                title: _title.text.trim(),
                date: _date.text.trim(),
                endDate: _endDate.text.trim(),
                time: _time.text.trim(),
                eventType: _eventType.trim(),
                projectId: projectId,
                description: _description.text.trim(),
                createdById: widget.defaultCreatedById,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.controller,
    this.requiredField = false,
  });

  final String label;
  final TextEditingController controller;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      validator: requiredField
          ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
          : null,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today, size: 16),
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
        ),
      ),
    );
  }
}
