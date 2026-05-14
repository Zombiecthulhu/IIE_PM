import 'baserow_parsing.dart';

/// Row in Contacts (747). Linked to a Company (746).
class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.firstName,
    required this.lastName,
    required this.companyId,
    required this.companyName,
    required this.phone,
    required this.email,
    required this.active,
  });

  final int id;
  final String name;
  final String firstName;
  final String lastName;
  final int companyId;
  final String companyName;
  final String phone;
  final String email;
  final bool active;

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      id: asInt(json['id']),
      name: asString(json['Name']),
      firstName: asString(json['First Name']),
      lastName: asString(json['Last Name']),
      companyId: firstLinkId(json['Company']),
      companyName: firstLinkValue(json['Company']),
      phone: asString(json['Phone number']),
      email: asString(json['Email']),
      active: asBool(json['Active']),
    );
  }
}
