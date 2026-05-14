import 'baserow_parsing.dart';

/// Row in Fuel Cards (787). Schema is loose: primary text + Shell/Visa numbers.
class FuelCard {
  const FuelCard({
    required this.id,
    required this.label,
    required this.shellCard,
    required this.visaCard,
  });

  final int id;
  final String label;
  final String shellCard;
  final String visaCard;

  factory FuelCard.fromJson(Map<String, dynamic> json) {
    return FuelCard(
      id: asInt(json['id']),
      label: asString(json['Field 1']),
      shellCard: asString(json['Shell Card']),
      visaCard: asString(json['Visa Card']),
    );
  }
}
