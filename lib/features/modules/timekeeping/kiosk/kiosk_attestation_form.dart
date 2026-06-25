import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../models/time_attestation_question.dart';

/// Checkbox list for attestation questions (791).
class KioskAttestationForm extends StatefulWidget {
  const KioskAttestationForm({
    super.key,
    required this.questions,
    required this.initialAnswers,
    required this.onChanged,
  });

  final List<TimeAttestationQuestion> questions;
  final Map<int, bool> initialAnswers;
  final ValueChanged<Map<int, bool>> onChanged;

  @override
  State<KioskAttestationForm> createState() => _KioskAttestationFormState();
}

class _KioskAttestationFormState extends State<KioskAttestationForm> {
  late Map<int, bool> _answers;

  @override
  void initState() {
    super.initState();
    _answers = Map<int, bool>.from(widget.initialAnswers);
  }

  void _toggle(int id, bool? v) {
    setState(() => _answers[id] = v == true);
    widget.onChanged(_answers);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return const Text(
        'No attestation questions configured.',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final q in widget.questions)
          CheckboxListTile(
            value: _answers[q.id] == true,
            onChanged: (v) => _toggle(q.id, v),
            title: Text(
              q.question,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            subtitle: q.required
                ? const Text('Required', style: TextStyle(fontSize: 12))
                : null,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
      ],
    );
  }
}
