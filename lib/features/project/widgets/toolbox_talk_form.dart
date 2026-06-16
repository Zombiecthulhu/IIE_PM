import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/toolbox_talks_repository.dart';
import '../../../models/employee.dart';
import '../../../models/project.dart';
import '../../../models/toolbox_talk_topic.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/project_data_providers.dart';
import 'daily_report_defaults.dart';
import 'toolbox_talk_presenter_guide.dart';

/// Record a toolbox talk: presenter script first, then crew attendance.
class ToolboxTalkFormDialog extends ConsumerStatefulWidget {
  const ToolboxTalkFormDialog({
    super.key,
    required this.project,
    this.initialTopicId,
  });

  final Project project;
  final int? initialTopicId;

  static Future<bool?> show(
    BuildContext context,
    Project project, {
    int? initialTopicId,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ToolboxTalkFormDialog(
        project: project,
        initialTopicId: initialTopicId,
      ),
    );
  }

  @override
  ConsumerState<ToolboxTalkFormDialog> createState() =>
      _ToolboxTalkFormDialogState();
}

class _ToolboxTalkFormDialogState extends ConsumerState<ToolboxTalkFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _location = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  int? _topicId;
  Employee? _presentedBy;
  final _selectedAttendees = <int>{};
  bool _submitting = false;
  Object? _submitError;

  @override
  void initState() {
    super.initState();
    _topicId = widget.initialTopicId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyDefaults());
  }

  void _applyDefaults() {
    final employees = ref.read(allEmployeesProvider).valueOrNull;
    if (employees == null) return;
    final auth = ref.read(authNotifierProvider);
    final match = employeeForAuth(auth, employees);
    if (match != null && mounted) {
      setState(() => _presentedBy = match);
    }
  }

  @override
  void dispose() {
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  ToolboxTalkTopic? _selectedTopic(List<ToolboxTalkTopic> topics) {
    if (_topicId == null) return null;
    for (final t in topics) {
      if (t.id == _topicId) return t;
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_topicId == null) {
      setState(() => _submitError = 'Select a topic');
      return;
    }
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await ref.read(toolboxTalksRepositoryProvider).create(
            ToolboxTalkInput(
              projectId: widget.project.id,
              date: _isoDate(_date),
              topicId: _topicId!,
              attendeeIds: _selectedAttendees.toList(),
              presentedById: _presentedBy?.id,
              location: _location.text.trim(),
              notes: _notes.text.trim(),
            ),
          );
      if (!mounted) return;
      ref.invalidate(toolboxTalksByProjectProvider(widget.project.id));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError = e;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final topicsAsync = ref.watch(toolboxTalkTopicsProvider);
    final employeesAsync = ref.watch(allEmployeesProvider);
    final topics = topicsAsync.valueOrNull ?? const <ToolboxTalkTopic>[];
    final selectedTopic = _selectedTopic(topics);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 860),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(project: widget.project),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      topicsAsync.when(
                        loading: () =>
                            const LinearProgressIndicator(minHeight: 2),
                        error: (e, _) => Text(
                          'Could not load topics: $e',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.statusInactive,
                          ),
                        ),
                        data: (list) {
                          if (list.isEmpty) {
                            return const Text(
                              'No toolbox talk topics in Baserow (table 789). '
                              'Add topics with talking points first.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            );
                          }
                          return DropdownButtonFormField<int>(
                            decoration: const InputDecoration(
                              labelText: 'Safety topic *',
                            ),
                            value: _topicId,
                            items: [
                              for (final t in list)
                                DropdownMenuItem(
                                  value: t.id,
                                  child: Text(
                                    t.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: _submitting
                                ? null
                                : (v) => setState(() => _topicId = v),
                            validator: (v) =>
                                v == null ? 'Select a topic' : null,
                          );
                        },
                      ),
                      if (selectedTopic != null) ...[
                        const SizedBox(height: 12),
                        ToolboxTalkPresenterGuide(topic: selectedTopic),
                      ],
                      const SizedBox(height: 16),
                      const _SectionLabel('Record attendance'),
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Date'),
                        subtitle: Text(_prettyDate(_date)),
                        trailing: IconButton(
                          icon: const Icon(Icons.calendar_today_outlined),
                          onPressed: _submitting ? null : _pickDate,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _PresentedByPicker(
                        async: employeesAsync,
                        selected: _presentedBy,
                        onChange: (e) => setState(() => _presentedBy = e),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _location,
                        decoration: const InputDecoration(
                          labelText: 'Location (optional)',
                        ),
                        enabled: !_submitting,
                      ),
                      const SizedBox(height: 8),
                      _AttendeePicker(
                        async: employeesAsync,
                        selected: _selectedAttendees,
                        onToggle: (id) => setState(() {
                          if (_selectedAttendees.contains(id)) {
                            _selectedAttendees.remove(id);
                          } else {
                            _selectedAttendees.add(id);
                          }
                        }),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _notes,
                        decoration: const InputDecoration(
                          labelText: 'Session notes (optional)',
                        ),
                        maxLines: 2,
                        enabled: !_submitting,
                      ),
                      if (_submitError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          '$_submitError',
                          style: const TextStyle(
                            color: AppColors.statusInactive,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        _submitting ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save attendance'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _isoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _prettyDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: AppColors.textSecondary,
        letterSpacing: 0.45,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          const Icon(Icons.record_voice_over_outlined,
              size: 20, color: AppColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Give Toolbox Talk',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                Text(
                  project.projectNumber.isEmpty
                      ? project.name
                      : '${project.projectNumber} · ${project.name}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendeePicker extends StatelessWidget {
  const _AttendeePicker({
    required this.async,
    required this.selected,
    required this.onToggle,
  });

  final AsyncValue<List<Employee>> async;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Attendees',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${selected.length} selected',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        async.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (e, _) => Text(
            'Failed to load employees: $e',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.statusInactive,
            ),
          ),
          data: (employees) {
            final active = employees.where((e) => e.active).toList();
            if (active.isEmpty) {
              return const Text(
                'No active employees',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              );
            }
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in active)
                  FilterChip(
                    label: Text(
                      e.firstName.isNotEmpty
                          ? '${e.firstName} ${e.lastName}'.trim()
                          : e.name,
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: selected.contains(e.id),
                    onSelected: (_) => onToggle(e.id),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PresentedByPicker extends StatelessWidget {
  const _PresentedByPicker({
    required this.async,
    required this.selected,
    required this.onChange,
  });

  final AsyncValue<List<Employee>> async;
  final Employee? selected;
  final ValueChanged<Employee?> onChange;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (e, _) => Text(
        'Failed to load employees: $e',
        style: const TextStyle(fontSize: 11, color: AppColors.statusInactive),
      ),
      data: (employees) {
        final active = employees.where((e) => e.active).toList();
        return DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Presented by'),
          value: selected?.id,
          items: [
            const DropdownMenuItem(value: null, child: Text('—')),
            for (final e in active)
              DropdownMenuItem(
                value: e.id,
                child: Text(
                  e.firstName.isNotEmpty
                      ? '${e.firstName} ${e.lastName}'.trim()
                      : e.name,
                ),
              ),
          ],
          onChanged: (id) {
            if (id == null) {
              onChange(null);
              return;
            }
            onChange(active.firstWhere((e) => e.id == id));
          },
        );
      },
    );
  }
}
