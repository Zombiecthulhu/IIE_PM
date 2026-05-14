import 'baserow_parsing.dart';

/// Row in Customers / Companies (746).
class Company {
  const Company({
    required this.id,
    required this.name,
    required this.primaryContactId,
    required this.phone,
    required this.billingAddress,
    required this.paymentTerms,
    required this.active,
  });

  final int id;
  final String name;
  final int primaryContactId;
  final String phone;
  final String billingAddress;
  final List<String> paymentTerms;
  final bool active;

  factory Company.fromJson(Map<String, dynamic> json) {
    return Company(
      id: asInt(json['id']),
      name: asString(json['Company Name']),
      primaryContactId: firstLinkId(json['Primary Contact']),
      phone: asString(json['Phone number']),
      billingAddress: asString(json['Billing Address']),
      paymentTerms: linkValues(json['Payment Terms']),
      active: asBool(json['Active']),
    );
  }
}
