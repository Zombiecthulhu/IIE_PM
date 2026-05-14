import 'baserow_parsing.dart';

/// Lightweight read of a row in Employees (745). We carry only what the
/// project-workspace tabs need today; the full HR shape can come later.
class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.firstName,
    required this.lastName,
    required this.role,
    required this.email,
    required this.phone,
    required this.active,
  });

  final int id;
  final String name;
  final String firstName;
  final String lastName;
  final String role;
  final String email;
  final String phone;
  final bool active;

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: asInt(json['id']),
      name: asString(json['Name']),
      firstName: asString(json['First Name']),
      lastName: asString(json['Last Name']),
      role: asString(json['Role']),
      email: asString(json['Email']),
      phone: asString(json['Phone number']),
      active: asBool(json['Active']),
    );
  }
}
