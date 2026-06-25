import 'package:flutter/material.dart';

const List<String> kChangeOrderPricingMethods = [
  'Lump Sum',
  'T&M',
  'Unit Price',
];

const List<String> kChangeOrderReasons = [
  'Design Change',
  'Field Condition',
  'Owner Request',
  'RFI',
  'Unforeseen Condition',
  'Code Requirement',
  'Other',
];

/// Editable header fields for a change order. Controllers/values are owned by the
/// detail page so it can read them on save.
class ChangeOrderHeaderForm extends StatelessWidget {
  const ChangeOrderHeaderForm({
    super.key,
    required this.enabled,
    required this.title,
    required this.description,
    required this.scheduleDays,
    required this.customerPo,
    required this.notes,
    required this.pricingMethod,
    required this.reason,
    required this.onPricingChanged,
    required this.onReasonChanged,
  });

  final bool enabled;
  final TextEditingController title;
  final TextEditingController description;
  final TextEditingController scheduleDays;
  final TextEditingController customerPo;
  final TextEditingController notes;
  final String? pricingMethod;
  final String? reason;
  final ValueChanged<String?> onPricingChanged;
  final ValueChanged<String?> onReasonChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: title,
          enabled: enabled,
          decoration: const InputDecoration(
            labelText: 'Title',
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String>(
                initialValue: pricingMethod,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Pricing method',
                  isDense: true,
                ),
                items: [
                  for (final m in kChangeOrderPricingMethods)
                    DropdownMenuItem(value: m, child: Text(m)),
                ],
                onChanged: enabled ? onPricingChanged : null,
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String>(
                initialValue: reason,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  isDense: true,
                ),
                items: [
                  for (final r in kChangeOrderReasons)
                    DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: enabled ? onReasonChanged : null,
              ),
            ),
            SizedBox(
              width: 150,
              child: TextField(
                controller: scheduleDays,
                enabled: enabled,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: false),
                decoration: const InputDecoration(
                  labelText: 'Schedule days',
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              width: 200,
              child: TextField(
                controller: customerPo,
                enabled: enabled,
                decoration: const InputDecoration(
                  labelText: 'Customer PO #',
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: description,
          enabled: enabled,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Description / scope',
            isDense: true,
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: notes,
          enabled: enabled,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Notes',
            isDense: true,
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }
}
