import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/baserow_client.dart';
import '../../../data/daily_reports_repository.dart';
import '../../../data/file_uploader.dart';
import '../../../data/weather_repository.dart';
import '../../../models/employee.dart';
import '../../../models/project.dart';
import '../../../state/auth_session_notifier.dart';
import '../../../state/cross_project_providers.dart';
import '../../../state/project_data_providers.dart';
import '../../modules/timekeeping/field_sign_in_support.dart';
import 'daily_report_defaults.dart';
import 'photo_picker_field.dart';

/// Modal form for creating a new Daily Report on a project. Picked images are
/// uploaded to Baserow user-files just before the row is created and attached
/// to the Daily Report's `Photos` file field.
class DailyReportFormDialog extends ConsumerStatefulWidget {
  const DailyReportFormDialog({super.key, required this.project});
  final Project project;

  static Future<bool?> show(BuildContext context, Project project) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DailyReportFormDialog(project: project),
    );
  }

  @override
  ConsumerState<DailyReportFormDialog> createState() =>
      _DailyReportFormDialogState();
}

class _DailyReportFormDialogState
    extends ConsumerState<DailyReportFormDialog> {
  final _formKey = GlobalKey<FormState>();

  DateTime _date = DateTime.now();
  final _weather = TextEditingController();
  final _temperature = TextEditingController();
  final _workPerformed = TextEditingController();
  final _equipmentUsed = TextEditingController();
  final _materialDelivered = TextEditingController();
  final _manpower = TextEditingController(text: '0');
  final _visitors = TextEditingController();
  final _safetyIncidents = TextEditingController();
  final _delays = TextEditingController();
  final _workHours = TextEditingController(text: defaultDailyReportWorkHours());
  final _notes = TextEditingController();
  double _percentComplete = 0;
  Employee? _submittedBy;
  final Set<int> _selectedCrew = <int>{};
  final List<PickedPhoto> _photos = <PickedPhoto>[];

  bool _submitting = false;
  String _submittingLabel = 'Submitting…';
  Object? _submitError;
  bool _loadingDefaults = false;
  String? _weatherStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyDefaults());
  }

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _applyDefaults({bool refreshCrew = true}) async {
    if (!mounted) return;
    setState(() {
      _loadingDefaults = true;
      _weatherStatus = 'Loading weather…';
    });

    try {
      final weather = await loadProjectWeather(
        repository: ref.read(weatherRepositoryProvider),
        project: widget.project,
      );
      if (!mounted) return;
      if (weather != null) {
        setState(() {
          _weather.text = weather.weather;
          _temperature.text = weather.temperature;
          _weatherStatus = null;
        });
      } else {
        setState(() {
          _weatherStatus = widget.project.locationDisplay == '—'
              ? 'No project location for weather'
              : 'Weather unavailable';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _weatherStatus = 'Weather unavailable');
      }
    }

    if (!mounted) return;

    if (refreshCrew) {
      try {
        final signs =
            await ref.read(signInsForDateProvider(_isoDate(_date)).future);
        if (!mounted) return;
        final crewIds = crewIdsFromSignIns(signs);
        setState(() {
          _selectedCrew
            ..clear()
            ..addAll(crewIds);
          _manpower.text = '${crewIds.length}';
        });
      } catch (_) {
        // Crew defaults are optional; user can pick manually.
      }
    }

    if (!mounted) return;

    final employees = await ref.read(allEmployeesProvider.future);
    if (!mounted) return;
    if (_submittedBy == null) {
      final auth = ref.read(authNotifierProvider);
      final match = employeeForAuth(auth, employees);
      if (match != null) {
        setState(() => _submittedBy = match);
      }
    }

    if (mounted) {
      setState(() => _loadingDefaults = false);
    }
  }

  @visibleForTesting
  void debugAddPhotos(List<PickedPhoto> photos) {
    setState(() => _photos.addAll(photos));
  }

  @override
  void dispose() {
    for (final c in [
      _weather,
      _temperature,
      _workPerformed,
      _equipmentUsed,
      _materialDelivered,
      _manpower,
      _visitors,
      _safetyIncidents,
      _delays,
      _workHours,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _date = picked);
      await _applyDefaults(refreshCrew: true);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _submitError = null;
      _submittingLabel = _photos.isEmpty
          ? 'Submitting…'
          : 'Uploading ${_photos.length} photo${_photos.length == 1 ? '' : 's'}…';
    });

    try {
      final uploaded = _photos.isEmpty
          ? <UploadedFile>[]
          : await ref.read(fileUploaderProvider).uploadAll(_photos);

      if (!mounted) return;
      setState(() => _submittingLabel = 'Saving report…');

      final input = DailyReportInput(
        projectId: widget.project.id,
        date: _isoDate(_date),
        weather: _weather.text.trim(),
        temperature: _temperature.text.trim(),
        workPerformed: _workPerformed.text.trim(),
        equipmentUsed: _equipmentUsed.text.trim(),
        materialDelivered: _materialDelivered.text.trim(),
        manpower: num.tryParse(_manpower.text.trim()) ?? 0,
        crewIds: _selectedCrew.toList(),
        visitors: _visitors.text.trim(),
        safetyIncidents: _safetyIncidents.text.trim(),
        delays: _delays.text.trim(),
        workHours: _workHours.text.trim(),
        percentComplete: _percentComplete.round(),
        submittedById: _submittedBy?.id,
        notes: _notes.text.trim(),
        photos: List.of(uploaded),
      );

      await ref.read(dailyReportsRepositoryProvider).create(input);
      if (!mounted) return;
      ref.invalidate(reportsByProjectProvider(widget.project.id));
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
    final employeesAsync = ref.watch(allEmployeesProvider);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(project: widget.project, date: _date),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _DateRow(
                        date: _date,
                        onPick: _pickDate,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                              child: _field(
                                  controller: _weather,
                                  label: 'Weather',
                                  hint: 'Clear, Rain, Overcast…',
                                  readOnly: _loadingDefaults)),
                          const SizedBox(width: 8),
                          SizedBox(
                              width: 140,
                              child: _field(
                                  controller: _temperature,
                                  label: 'Temperature',
                                  hint: '72°F',
                                  readOnly: _loadingDefaults)),
                        ],
                      ),
                      if (_weatherStatus != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _weatherStatus!,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      _field(
                        controller: _workPerformed,
                        label: 'Work Performed *',
                        hint: 'What the crew did today',
                        minLines: 3,
                        maxLines: 6,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                              child: _field(
                                  controller: _equipmentUsed,
                                  label: 'Equipment Used',
                                  hint: 'Lift, scissor lift, …')),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _field(
                                  controller: _materialDelivered,
                                  label: 'Material Delivered',
                                  hint: 'Conduit, panels, …')),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 120,
                            child: _field(
                              controller: _manpower,
                              label: 'Manpower',
                              hint: '0',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                _label(
                                    '% Complete  —  ${_percentComplete.round()}%'),
                                Slider(
                                  min: 0,
                                  max: 100,
                                  divisions: 100,
                                  value: _percentComplete,
                                  label: '${_percentComplete.round()}%',
                                  onChanged: (v) => setState(
                                      () => _percentComplete = v),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _field(
                          controller: _workHours,
                          label: 'Work Hours',
                          hint: defaultDailyReportWorkHours()),
                      const SizedBox(height: 8),
                      _CrewPicker(
                        async: employeesAsync,
                        selected: _selectedCrew,
                        onToggle: (id) => setState(() {
                          if (_selectedCrew.contains(id)) {
                            _selectedCrew.remove(id);
                          } else {
                            _selectedCrew.add(id);
                          }
                          _manpower.text = '${_selectedCrew.length}';
                        }),
                      ),
                      const SizedBox(height: 8),
                      _SubmittedByPicker(
                        async: employeesAsync,
                        selected: _submittedBy,
                        onChange: (e) => setState(() => _submittedBy = e),
                      ),
                      const SizedBox(height: 8),
                      _field(
                          controller: _visitors,
                          label: 'Visitors',
                          hint: 'Inspectors, GC, …'),
                      const SizedBox(height: 8),
                      _field(
                          controller: _safetyIncidents,
                          label: 'Safety Incidents',
                          hint: 'None / describe…',
                          maxLines: 3),
                      const SizedBox(height: 8),
                      _field(
                          controller: _delays,
                          label: 'Delays / Issues',
                          hint: 'Weather hold, missing material, …',
                          maxLines: 3),
                      const SizedBox(height: 8),
                      _field(
                          controller: _notes,
                          label: 'Notes',
                          hint: 'Anything else worth recording',
                          maxLines: 3),
                      const SizedBox(height: 12),
                      PhotoPickerField(
                        photos: _photos,
                        enabled: !_submitting,
                        onAdd: (picked) =>
                            setState(() => _photos.addAll(picked)),
                        onRemoveAt: (i) =>
                            setState(() => _photos.removeAt(i)),
                      ),
                      if (_submitError != null) ...[
                        const SizedBox(height: 12),
                        _ErrorBanner(error: _submitError!),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white),
                          )
                        : const Icon(Icons.check, size: 16),
                    label:
                        Text(_submitting ? _submittingLabel : 'Submit'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
            letterSpacing: 0.3,
          ),
        ),
      );

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    int? minLines,
    int? maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    bool readOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextFormField(
          controller: controller,
          minLines: minLines,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          readOnly: readOnly,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.project, required this.date});
  final Project project;
  final DateTime date;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      child: Row(
        children: [
          const Icon(Icons.assessment_outlined,
              size: 18, color: AppColors.navy),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'New Daily Report',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${project.projectNumber}  ·  ${project.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.date, required this.onPick});
  final DateTime date;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    String f(DateTime d) =>
        '${_dow(d.weekday)}, ${_mon(d.month)} ${d.day}, ${d.year}';
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.navy.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today,
                  size: 14, color: AppColors.navy),
              const SizedBox(width: 6),
              Text(
                f(date),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.edit_calendar_outlined, size: 14),
          label: const Text('Change'),
          style: OutlinedButton.styleFrom(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            textStyle: const TextStyle(fontSize: 11),
            minimumSize: const Size(0, 32),
          ),
        ),
      ],
    );
  }

  static String _dow(int d) {
    const days = [
      '', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
    ];
    return d >= 1 && d <= 7 ? days[d] : '';
  }

  static String _mon(int m) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return m >= 1 && m <= 12 ? months[m] : '';
  }
}

class _CrewPicker extends StatelessWidget {
  const _CrewPicker({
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
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text(
            'Crew on site',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              letterSpacing: 0.3,
            ),
          ),
        ),
        async.when(
          loading: () => const SizedBox(
            height: 24,
            child: LinearProgressIndicator(minHeight: 2),
          ),
          error: (e, _) => Text(
            'Failed to load employees: $e',
            style: const TextStyle(
                fontSize: 11, color: AppColors.statusInactive),
          ),
          data: (employees) {
            final active =
                employees.where((e) => e.active).toList();
            if (active.isEmpty) {
              return const Text(
                'No active employees',
                style: TextStyle(
                    fontSize: 11, color: AppColors.textSecondary),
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

class _SubmittedByPicker extends StatelessWidget {
  const _SubmittedByPicker({
    required this.async,
    required this.selected,
    required this.onChange,
  });
  final AsyncValue<List<Employee>> async;
  final Employee? selected;
  final ValueChanged<Employee?> onChange;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text(
            'Submitted by',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              letterSpacing: 0.3,
            ),
          ),
        ),
        async.when(
          loading: () => const SizedBox(
            height: 24,
            child: LinearProgressIndicator(minHeight: 2),
          ),
          error: (e, _) => Text(
            'Failed to load employees: $e',
            style: const TextStyle(
                fontSize: 11, color: AppColors.statusInactive),
          ),
          data: (employees) {
            final active = employees.where((e) => e.active).toList();
            return DropdownButtonFormField<Employee?>(
              initialValue: selected,
              decoration: const InputDecoration(
                isDense: true,
                hintText: '— select foreman —',
              ),
              items: [
                const DropdownMenuItem(
                    value: null,
                    child: Text('— unassigned —',
                        style: TextStyle(fontSize: 12))),
                for (final e in active)
                  DropdownMenuItem(
                    value: e,
                    child: Text(
                      e.firstName.isNotEmpty
                          ? '${e.firstName} ${e.lastName}'.trim()
                          : e.name,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
              onChanged: onChange,
            );
          },
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        border: Border.all(color: Colors.red.shade200),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Submit failed: $error',
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.red.shade900,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
