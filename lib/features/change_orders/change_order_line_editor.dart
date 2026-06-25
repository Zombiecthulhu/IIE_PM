import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../data/change_order_line_items_repository.dart';
import '../../models/change_order_line_item.dart';
import 'change_order_ui.dart';

/// Mutable editor state for one line item. Owns its text controllers; the parent
/// page is responsible for calling [dispose].
class LineDraft {
  LineDraft({
    this.id,
    this.type = ChangeOrderLineType.labor,
    String description = '',
    num quantity = 1,
    String unit = '',
    num unitCost = 0,
    num markupPercent = 0,
  })  : description = TextEditingController(text: description),
        quantity = TextEditingController(text: _numText(quantity)),
        unit = TextEditingController(text: unit),
        unitCost = TextEditingController(text: _numText(unitCost)),
        markup = TextEditingController(text: _numText(markupPercent));

  final int? id;
  ChangeOrderLineType type;
  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController unit;
  final TextEditingController unitCost;
  final TextEditingController markup;

  static String _numText(num v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toString();
  }

  num get _qty => num.tryParse(quantity.text.trim()) ?? 0;
  num get _cost => num.tryParse(unitCost.text.trim()) ?? 0;
  num get _markup => num.tryParse(markup.text.trim()) ?? 0;

  num get lineTotal => _qty * _cost * (1 + _markup / 100);

  factory LineDraft.fromItem(ChangeOrderLineItem item) => LineDraft(
        id: item.id,
        type: item.type,
        description: item.description,
        quantity: item.quantity,
        unit: item.unit,
        unitCost: item.unitCost,
        markupPercent: item.markupPercent,
      );

  ChangeOrderLineInput toInput() => ChangeOrderLineInput(
        id: id,
        type: type,
        description: description.text.trim(),
        quantity: _qty,
        unit: unit.text.trim(),
        unitCost: _cost,
        markupPercent: _markup,
      );

  void dispose() {
    description.dispose();
    quantity.dispose();
    unit.dispose();
    unitCost.dispose();
    markup.dispose();
  }
}

/// Card-per-line editor with a live grand total. Works on phone + desktop.
class ChangeOrderLineEditor extends StatelessWidget {
  const ChangeOrderLineEditor({
    super.key,
    required this.drafts,
    required this.enabled,
    required this.onChanged,
    required this.onAdd,
    required this.onRemove,
  });

  final List<LineDraft> drafts;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onAdd;
  final void Function(int index) onRemove;

  num get total => drafts.fold<num>(0, (sum, d) => sum + d.lineTotal);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < drafts.length; i++) ...[
          _LineCard(
            draft: drafts[i],
            enabled: enabled,
            onChanged: onChanged,
            onRemove: () => onRemove(i),
          ),
          const SizedBox(height: 8),
        ],
        if (enabled)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add line'),
            ),
          ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.navy.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total cost impact',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              Text(
                coMoney(total),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.draft,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  final LineDraft draft;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<ChangeOrderLineType>(
                  initialValue: draft.type,
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Type',
                    isDense: true,
                  ),
                  items: [
                    for (final t in ChangeOrderLineType.values)
                      DropdownMenuItem(
                        value: t,
                        child: Text(changeOrderLineTypeLabel(t)),
                      ),
                  ],
                  onChanged: enabled
                      ? (v) {
                          if (v != null) {
                            draft.type = v;
                            onChanged();
                          }
                        }
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: draft.description,
                  enabled: enabled,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    isDense: true,
                  ),
                ),
              ),
              if (enabled) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Remove line',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close, size: 18),
                  color: Colors.red.shade700,
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _numField(draft.quantity, 'Qty')),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: draft.unit,
                  enabled: enabled,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _numField(draft.unitCost, r'Unit $')),
              const SizedBox(width: 8),
              Expanded(child: _numField(draft.markup, 'Markup %')),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Line total',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      coMoney(draft.lineTotal),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _numField(TextEditingController c, String label) {
    return TextField(
      controller: c,
      enabled: enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
      ],
      decoration: InputDecoration(labelText: label, isDense: true),
      onChanged: (_) => onChanged(),
    );
  }
}
