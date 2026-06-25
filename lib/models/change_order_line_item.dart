import 'baserow_parsing.dart';

/// Cost-breakdown category for a change-order line.
enum ChangeOrderLineType { labor, material, equipment, subcontractor, other }

ChangeOrderLineType changeOrderLineTypeFromString(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'labor':
      return ChangeOrderLineType.labor;
    case 'material':
      return ChangeOrderLineType.material;
    case 'equipment':
      return ChangeOrderLineType.equipment;
    case 'subcontractor':
      return ChangeOrderLineType.subcontractor;
    default:
      return ChangeOrderLineType.other;
  }
}

String changeOrderLineTypeLabel(ChangeOrderLineType t) {
  switch (t) {
    case ChangeOrderLineType.labor:
      return 'Labor';
    case ChangeOrderLineType.material:
      return 'Material';
    case ChangeOrderLineType.equipment:
      return 'Equipment';
    case ChangeOrderLineType.subcontractor:
      return 'Subcontractor';
    case ChangeOrderLineType.other:
      return 'Other';
  }
}

/// Row in Change Order Line Items (794).
class ChangeOrderLineItem {
  const ChangeOrderLineItem({
    required this.id,
    required this.name,
    required this.changeOrderId,
    required this.type,
    required this.description,
    required this.quantity,
    required this.unit,
    required this.unitCost,
    required this.markupPercent,
  });

  final int id;
  final String name;
  final int changeOrderId;
  final ChangeOrderLineType type;
  final String description;
  final num quantity;
  final String unit;
  final num unitCost;
  final num markupPercent;

  /// quantity x unit cost x (1 + markup%). Computed client-side; Baserow keeps a
  /// matching `Line Total` formula for reporting in the table UI.
  num get lineTotal => quantity * unitCost * (1 + markupPercent / 100);

  factory ChangeOrderLineItem.fromJson(Map<String, dynamic> json) {
    return ChangeOrderLineItem(
      id: asInt(json['id']),
      name: asString(json['Name']),
      changeOrderId: firstLinkId(json['Change Order']),
      type: changeOrderLineTypeFromString(asString(json['Type'])),
      description: asString(json['Description']),
      quantity: asNum(json['Quantity']),
      unit: asString(json['Unit']),
      unitCost: asNum(json['Unit Cost']),
      markupPercent: asNum(json['Markup %']),
    );
  }
}
