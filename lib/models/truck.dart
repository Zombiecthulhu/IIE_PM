import 'baserow_parsing.dart';

/// Row in Trucks / Fleet (785).
class Truck {
  const Truck({
    required this.id,
    required this.truckNumber,
    required this.yearMakeModel,
    required this.active,
    required this.vin,
    required this.tag,
    required this.driver,
    required this.financed,
    required this.insuranceNumber,
    required this.financer,
    required this.balance,
    required this.loanNumber,
  });

  final int id;
  final String truckNumber;
  final String yearMakeModel;
  final bool active;
  final String vin;
  final String tag;
  final String driver;
  final bool financed;
  final String insuranceNumber;
  final String financer;
  final String balance;
  final String loanNumber;

  factory Truck.fromJson(Map<String, dynamic> json) {
    return Truck(
      id: asInt(json['id']),
      truckNumber: asString(json['Truck #']),
      yearMakeModel: asString(json['Year Make Model']),
      active: asBool(json['Active']),
      vin: asString(json['VIN #']),
      tag: asString(json['TAG #']),
      driver: asString(json['Driver']),
      financed: asBool(json['Financed']),
      insuranceNumber: asString(json['Insurance #']),
      financer: asString(json['Financer']),
      balance: asString(json['Approx. Balance']),
      loanNumber: asString(json['Loan #']),
    );
  }
}
