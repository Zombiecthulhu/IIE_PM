import 'baserow_parsing.dart';

/// Row in Equipment (768).
class Equipment {
  const Equipment({
    required this.id,
    required this.name,
    required this.make,
    required this.model,
    required this.year,
    required this.vin,
    required this.color,
    required this.truckNumber,
    required this.uuid,
  });

  final int id;
  final String name;
  final String make;
  final String model;
  final String year;
  final String vin;
  final String color;
  final String truckNumber;
  final String uuid;

  String get displayName {
    if (name.isNotEmpty) return name;
    final parts = [year, make, model].where((s) => s.isNotEmpty);
    return parts.isEmpty ? '(unnamed)' : parts.join(' ');
  }

  factory Equipment.fromJson(Map<String, dynamic> json) {
    return Equipment(
      id: asInt(json['id']),
      name: asString(json['Name']),
      make: asString(json['Make']),
      model: asString(json['Model']),
      year: asString(json['Year']),
      vin: asString(json['VIN']),
      color: asString(json['Color']),
      truckNumber: asString(json['IIE Truck Number']),
      uuid: asString(json['UUID']),
    );
  }
}
